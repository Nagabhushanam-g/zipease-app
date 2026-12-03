import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:zipease/services/archive_library.dart';
import 'package:zipease/services/archive_service.dart';
import 'package:zipease/services/library_backup_service.dart';

void main() {
  test('Backup and restore preserve ZIPs, source names and nested folders',
      () async {
    final temp = await Directory.systemTemp.createTemp('zipease_backup_test_');
    try {
      final sourceRoot = Directory(p.join(temp.path, 'source_library'));
      final destinationRoot = Directory(p.join(temp.path, 'restored_library'));
      final source = ArchiveLibrary(root: sourceRoot);
      final destination = ArchiveLibrary(root: destinationRoot);
      final zipBytes = <int>[80, 75, 3, 4, 0, 0, 255, 128];
      final originalZip = File(p.join(temp.path, 'Monthly Report.zip'));
      await originalZip.writeAsBytes(zipBytes);
      await source.keep(ArchiveOutput(
        path: originalZip.path, fileCount: 1, isDirectory: false,
      ));

      final extracted = Directory(p.join(temp.path, 'extracted'));
      await Directory(p.join(extracted.path, 'reports', 'empty'))
          .create(recursive: true);
      final report = File(p.join(extracted.path, 'reports', 'report.txt'));
      await report.writeAsString('preserve report');
      await source.keep(ArchiveOutput(
        path: extracted.path, fileCount: 1, isDirectory: true,
      ), sourceName: 'Source_Files.zip');

      // Destination already has a file. Restore must never erase it.
      final other = File(p.join(temp.path, 'Existing.zip'));
      await other.writeAsBytes([80, 75, 3, 4, 5, 6]);
      await destination.keep(ArchiveOutput(
        path: other.path, fileCount: 1, isDirectory: false,
      ));

      final service = LibraryBackupService(
        libraryRoot: sourceRoot, temporaryRoot: temp,
      );
      final zip = await service.createBackup();
      expect(await zip.exists(), isTrue);
      final restoration = LibraryBackupService(
        libraryRoot: destinationRoot, temporaryRoot: temp,
      );
      final result = await restoration.restoreBackup(zip.path);
      expect(result.createdArchives, 1);
      expect(result.extractedArchives, 1);

      final all = await destination.files();
      expect(all.where((e) => e.created).length, 2);
      expect(all.where((e) => !e.created).length, 1);
      final createdNames = all.where((e) => e.created)
          .map((e) => e.name).toSet();
      expect(createdNames, containsAll(['Existing.zip', 'Monthly Report.zip']));
      final imported = all.singleWhere((e) => e.name == 'Monthly Report.zip');
      expect(await File(imported.path).readAsBytes(), zipBytes);
      final existing = all.singleWhere((e) => e.name == 'Existing.zip');
      expect(await File(existing.path).readAsBytes(),
          [80, 75, 3, 4, 5, 6]);
      final restoredFile = all.singleWhere((e) => !e.created);
      final restoredId = p.split(restoredFile.relativePath).first;
      expect(await destination.extractionName(restoredId), 'Source_Files.zip');
      final restoredDir = await destination.sessionDirectory(restoredId);
      expect(await File(p.join(restoredDir.path, 'reports', 'report.txt'))
          .readAsString(), 'preserve report');
      expect(await Directory(p.join(restoredDir.path, 'reports', 'empty'))
          .exists(), isTrue);

      // Importing the same backup again adds fresh sessions, never overwrites.
      final second = await restoration.restoreBackup(zip.path);
      expect(second.totalArchives, 2);
      expect((await destination.files()).length, 5);
      expect(await File(existing.path).readAsBytes(),
          [80, 75, 3, 4, 5, 6]);
    } finally {
      if (await temp.exists()) await temp.delete(recursive: true);
    }
  });

  test('Refuse unrelated ZIP without modifying saved My Files', () async {
    final temp = await Directory.systemTemp.createTemp('zipease_reject_test_');
    try {
      final root = Directory(p.join(temp.path, 'library'));
      final library = ArchiveLibrary(root: root);
      final existing = File(p.join(temp.path, 'existing.zip'));
      await existing.writeAsBytes([80, 75, 3, 4]);
      await library.keep(ArchiveOutput(
        path: existing.path, fileCount: 1, isDirectory: false,
      ));

      final unrelated = File(p.join(temp.path, 'not-a-backup.zip'));
      final input = File(p.join(temp.path, 'document.txt'));
      await input.writeAsString('ordinary ZIP');
      final encoder = ZipFileEncoder();
      encoder.create(unrelated.path);
      await encoder.addFile(input, 'document.txt');
      await encoder.close();

      final restore = LibraryBackupService(
        libraryRoot: root, temporaryRoot: temp,
      );
      await expectLater(restore.restoreBackup(unrelated.path),
          throwsFormatException);
      final entries = await library.files();
      expect(entries.length, 1);
      expect(entries.single.name, 'existing.zip');
    } finally {
      if (await temp.exists()) await temp.delete(recursive: true);
    }
  });
}
