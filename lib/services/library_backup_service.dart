import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'archive_guard.dart';
import 'archive_library.dart';
import 'archive_service.dart';

class BackupRestoreResult {
  const BackupRestoreResult({
    required this.createdArchives,
    required this.extractedArchives,
  });

  final int createdArchives;
  final int extractedArchives;
  int get totalArchives => createdArchives + extractedArchives;
}

/// Portable, versioned backup for everything stored under My Files.
///
/// A ZIP contains manifest.json and created/<session>/... and
/// extracted/<session>/... directories. No Android-specific path is exported.
/// Restore creates fresh session IDs so existing app data is never overwritten.
class LibraryBackupService {
  LibraryBackupService({Directory? libraryRoot, Directory? temporaryRoot})
      : _libraryRootOverride = libraryRoot,
        _temporaryRootOverride = temporaryRoot;

  final Directory? _libraryRootOverride;
  final Directory? _temporaryRootOverride;
  static const _format = 'zipease-my-files';
  static const _version = 1;
  static final _safeId = RegExp(r'^[A-Za-z0-9_-]{1,128}$');

  Future<Directory> _root() async => _libraryRootOverride ??
      Directory(p.join(
        (await getApplicationDocumentsDirectory()).path,
        'zipease_library',
      ));

  Future<Directory> _temp() async => _temporaryRootOverride ??
      await getTemporaryDirectory();

  static String _validateId(Object? value) {
    if (value is! String || !_safeId.hasMatch(value) ||
        value.startsWith('.pending_') || value == '.' || value == '..') {
      throw const FormatException('Invalid backup archive identifier.');
    }
    return value;
  }

  /// Copy every directory and file without following links. Preserve empty
  /// folders. Only app-created library directories are eligible.
  Future<void> _copyTree(Directory source, Directory target) async {
    await target.create(recursive: true);
    await for (final entity in source.list(followLinks: false)) {
      final destination = p.join(target.path, p.basename(entity.path));
      if (entity is Link) {
        throw const FormatException('Linked files cannot be backed up.');
      }
      if (entity is Directory) {
        await _copyTree(entity, Directory(destination));
      } else if (entity is File) {
        await entity.copy(destination);
      }
    }
  }

  /// Build a temporary ZIP. The caller MUST export it using Android's
  /// document picker, then delete this temporary copy in a finally block.
  Future<File> createBackup() async {
    final root = await _root();
    final temp = await _temp();
    await temp.create(recursive: true);
    final staging = await temp.createTemp('zipease_backup_stage_');
    final stamp = DateTime.now().microsecondsSinceEpoch;
    final output = File(p.join(temp.path, 'ZipEase_My_Files_$stamp.zip'));
    final encoder = ZipFileEncoder();
    var encoderOpened = false;
    try {
      final createdIds = <String>[];
      final extracted = <Map<String, String>>[];
      final library = ArchiveLibrary(root: root);
      for (final kind in ['created', 'extracted']) {
        final source = Directory(p.join(root.path, kind));
        if (!await source.exists()) continue;
        final target = Directory(p.join(staging.path, kind));
        await for (final entity in source.list(followLinks: false)) {
          if (entity is! Directory) {
            if (entity is Link) {
              throw const FormatException('Unsafe linked library entry.');
            }
            continue;
          }
          final id = p.basename(entity.path);
          if (id.startsWith('.pending_')) continue;
          _validateId(id);
          await _copyTree(entity, Directory(p.join(target.path, id)));
          if (kind == 'created') {
            createdIds.add(id);
          } else {
            extracted.add({
              'id': id,
              'name': await library.extractionName(id),
            });
          }
        }
      }
      if (createdIds.isEmpty && extracted.isEmpty) {
        throw const FormatException('My Files is empty. Nothing to back up.');
      }
      await File(p.join(staging.path, 'manifest.json')).writeAsString(
        jsonEncode({
          'format': _format,
          'version': _version,
          'created': createdIds,
          'extracted': extracted,
        }),
      );
      encoder.create(output.path);
      encoderOpened = true;
      await encoder.addDirectory(
        staging,
        includeDirName: false,
        followLinks: false,
      );
      await encoder.close();
      encoderOpened = false;
      return output;
    } catch (_) {
      if (encoderOpened) {
        try { await encoder.close(); } catch (_) {}
      }
      if (await output.exists()) await output.delete();
      rethrow;
    } finally {
      if (await staging.exists()) await staging.delete(recursive: true);
    }
  }

  Future<BackupRestoreResult> restoreBackup(String sourcePath) async {
    final source = File(sourcePath);
    if (!await source.exists()) {
      throw const FormatException('Choose a ZipEase My Files backup ZIP.');
    }
    final temp = await _temp();
    await temp.create(recursive: true);
    final staging = await temp.createTemp('zipease_restore_stage_');
    final input = InputFileStream(source.path);
    Archive? archive;
    try {
      archive = ZipDecoder().decodeStream(input,
          verify: true, throwOnError: true);
      ArchiveGuard.validate(archive.files);

      final paths = <String>{};
      for (final item in archive.files) {
        final name = item.name.endsWith('/')
            ? item.name.substring(0, item.name.length - 1)
            : item.name;
        if (name.isNotEmpty) paths.add(name);
        final parts = name.split('/');
        final valid = name == 'manifest.json' ||
            (parts.length >= 2 && (parts[0] == 'created' ||
            parts[0] == 'extracted') &&
            (parts.length == 2 || (parts.length >= 3 &&
              parts.skip(2).every((x) => x.isNotEmpty))) &&
            (parts.length == 1 || _safeId.hasMatch(parts[1])));
        // Prefix directories 'created/' and 'extracted/' are also valid.
        if (!valid && name != 'created' && name != 'extracted') {
          throw const FormatException(
            'This ZIP is not a supported ZipEase My Files backup.',
          );
        }
      }
      if (!paths.contains('manifest.json')) {
        throw const FormatException(
          'Missing ZipEase backup manifest. Select a My Files backup.',
        );
      }
      await extractArchiveToDisk(
        archive, staging.path,
        throwOnError: true, allowAbsoluteSymlinks: false,
        maxSize: ArchiveGuard.maxExpandedBytes,
      );

      final parsed = jsonDecode(
        await File(p.join(staging.path, 'manifest.json')).readAsString(),
      );
      if (parsed is! Map || parsed['format'] != _format ||
          parsed['version'] != _version ||
          parsed['created'] is! List ||
          parsed['extracted'] is! List) {
        throw const FormatException('Unsupported ZipEase backup format.');
      }

      final created = <String>[];
      for (final raw in parsed['created'] as List) {
        created.add(_validateId(raw));
      }
      final extracted = <String, String>{};
      for (final raw in parsed['extracted'] as List) {
        if (raw is! Map || raw['name'] is! String) {
          throw const FormatException('Invalid backup extraction metadata.');
        }
        final id = _validateId(raw['id']);
        final name = raw['name'] as String;
        if (name.isEmpty || name.length > 255) {
          throw const FormatException('Invalid source ZIP name in backup.');
        }
        if (extracted.containsKey(id)) {
          throw const FormatException('Duplicate archive in backup.');
        }
        extracted[id] = name;
      }
      if (created.toSet().length != created.length ||
          (created.isEmpty && extracted.isEmpty)) {
        throw const FormatException('Invalid or empty ZipEase backup.');
      }

      // Validate the complete archive before copying anything into My Files.
      // This also prevents hidden/unlisted backup sessions from being imported.
      for (final kind in ['created', 'extracted']) {
        final parent = Directory(p.join(staging.path, kind));
        if (!await parent.exists()) continue;
        await for (final entity in parent.list(followLinks: false)) {
          if (entity is! Directory ||
              !(kind == 'created'
                  ? created.contains(p.basename(entity.path))
                  : extracted.containsKey(p.basename(entity.path)))) {
            throw const FormatException(
              'Unexpected session or linked entry in ZipEase backup.',
            );
          }
        }
      }
      final createdFiles = <File>[];
      for (final id in created) {
        final dir = Directory(p.join(staging.path, 'created', id));
        if (!await dir.exists()) {
          throw const FormatException('Backup has a missing created ZIP.');
        }
        final children = await dir.list(followLinks: false).toList();
        if (children.length != 1 || children.first is! File ||
            !children.first.path.toLowerCase().endsWith('.zip')) {
          throw const FormatException('Backup created ZIP data is invalid.');
        }
        createdFiles.add(children.first as File);
      }
      for (final id in extracted.keys) {
        if (!await Directory(p.join(staging.path, 'extracted', id)).exists()) {
          throw const FormatException('Backup has a missing extraction folder.');
        }
      }

      final root = await _root();
      final library = ArchiveLibrary(root: root);
      final added = <({String kind, String id})>[];
      try {
        for (final file in createdFiles) {
          final saved = await library.keep(ArchiveOutput(
            path: file.path, fileCount: 1, isDirectory: false,
          ));
          added.add((kind: 'created', id: p.basename(p.dirname(saved.path))));
        }
        for (final data in extracted.entries) {
          final saved = await library.keep(ArchiveOutput(
            path: p.join(staging.path, 'extracted', data.key),
            fileCount: 0, isDirectory: true,
          ), sourceName: data.value);
          added.add((kind: 'extracted', id: p.basename(saved.path)));
        }
      } catch (_) {
        // Roll back only sessions created by this import; never touch existing
        // archives, even if a later saved copy fails.
        for (final item in added.reversed) {
          try {
            final dir = Directory(p.join(root.path, item.kind, item.id));
            if (await dir.exists()) await dir.delete(recursive: true);
            if (item.kind == 'extracted') {
              final metadata = File(p.join(root.path,
                  '.zipease_meta', '${item.id}.json'));
              if (await metadata.exists()) await metadata.delete();
            }
          } catch (_) {}
        }
        rethrow;
      }
      return BackupRestoreResult(
        createdArchives: created.length,
        extractedArchives: extracted.length,
      );
    } finally {
      if (archive != null) await archive.clear();
      input.close();
      if (await staging.exists()) await staging.delete(recursive: true);
    }
  }
}
