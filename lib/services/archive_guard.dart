import 'package:archive/archive.dart';

/// Limits are deliberately conservative until larger archives can be tested.
class ArchiveGuard {
  static const int maxEntries = 10000;
  static const int maxPathCharacters = 1024;
  static const int maxExpandedBytes = 1024 * 1024 * 1024; // 1 GiB

  static void validate(Iterable<ArchiveFile> entries) {
    var count = 0;
    var total = 0;
    final names = <String>{};
    final files = <String>{};
    final portableNames = <String>{};

    for (final entry in entries) {
      count++;
      if (count > maxEntries) {
        throw const FormatException('This archive contains too many entries.');
      }
      final name = entry.name;
      if (name.length > maxPathCharacters) {
        throw const FormatException('A ZIP entry path is too long.');
      }
      if (name.isEmpty ||
          name.contains('\\') ||
          RegExp(r'[\x00-\x1F\x7F]').hasMatch(name) ||
          name.startsWith('/') ||
          RegExp(r'^[A-Za-z]:').hasMatch(name)) {
        throw FormatException('Unsafe file name in ZIP: $name');
      }
      final segments = name.split('/');
      for (var i = 0; i < segments.length; i++) {
        final segment = segments[i];
        if (segment.isNotEmpty && (segment.endsWith(' ') || segment.endsWith('.') ||
            RegExp(r'[<>:"|?*]').hasMatch(segment) ||
            RegExp(r'^(CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9])(\\..*)?
            (segments[i].isEmpty && i != segments.length - 1)) {
          throw FormatException('Unsafe file path in ZIP: $name');
        }
      }
      if (entry.isSymbolicLink || entry.isHardLink) {
        throw const FormatException('ZIP archives with links are not supported.');
      }
      final path = name.endsWith('/') ? name.substring(0, name.length - 1) : name;
      if (path.isEmpty || !names.add(path) ||
          !portableNames.add(path.toLowerCase())) {
        throw FormatException('Duplicate or empty file name: $name');
      }
      if (entry.isFile) files.add(path);
      if (entry.size < 0 || entry.size > maxExpandedBytes) {
        throw const FormatException('An archive entry is too large.');
      }
      total += entry.size;
      if (total > maxExpandedBytes) {
        throw const FormatException('The extracted contents exceed the 1 GiB safety limit.');
      }
    }

    // A ZIP must not contain a regular file that is also an ancestor of
    // another path. For example "reports" and "reports/jan.csv" cannot
    // coexist on disk; rejecting it before extraction avoids ambiguity,
    // accidental overwrites and platform-dependent file errors.
    for (final path in names) {
      final segments = path.split('/');
      var prefix = '';
      for (var i = 0; i < segments.length - 1; i++) {
        prefix = prefix.isEmpty ? segments[i] : '$prefix/${segments[i]}';
        if (files.contains(prefix)) {
          throw FormatException('Conflicting file and folder in ZIP: $path');
        }
      }
    }
  }
}
, caseSensitive: false).hasMatch(segment))) {
          throw FormatException('ZIP contains a non-portable file name: $name');
        }
        if (segments[i] == '.' || segments[i] == '..' ||
            (segments[i].isEmpty && i != segments.length - 1)) {
          throw FormatException('Unsafe file path in ZIP: $name');
        }
      }
      if (entry.isSymbolicLink || entry.isHardLink) {
        throw const FormatException('ZIP archives with links are not supported.');
      }
      final path = name.endsWith('/') ? name.substring(0, name.length - 1) : name;
      if (path.isEmpty || !names.add(path)) {
        throw FormatException('Duplicate or empty file name: $name');
      }
      if (entry.isFile) files.add(path);
      if (entry.size < 0 || entry.size > maxExpandedBytes) {
        throw const FormatException('An archive entry is too large.');
      }
      total += entry.size;
      if (total > maxExpandedBytes) {
        throw const FormatException('The extracted contents exceed the 1 GiB safety limit.');
      }
    }

    // A ZIP must not contain a regular file that is also an ancestor of
    // another path. For example "reports" and "reports/jan.csv" cannot
    // coexist on disk; rejecting it before extraction avoids ambiguity,
    // accidental overwrites and platform-dependent file errors.
    for (final path in names) {
      final segments = path.split('/');
      var prefix = '';
      for (var i = 0; i < segments.length - 1; i++) {
        prefix = prefix.isEmpty ? segments[i] : '$prefix/${segments[i]}';
        if (files.contains(prefix)) {
          throw FormatException('Conflicting file and folder in ZIP: $path');
        }
      }
    }
  }
}
