import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zipease/services/archive_guard.dart';

void main() {
  test('accepts safe ZIP entries', () {
    ArchiveGuard.validate([
      ArchiveFile.directory('folder/'),
      ArchiveFile.bytes('folder/readme.txt', [72, 105]),
    ]);
  });

  test('blocks parent traversal', () {
    expect(() => ArchiveGuard.validate([
      ArchiveFile.bytes('../private.txt', [1]),
    ]), throwsFormatException);
  });

  test('blocks absolute and Windows paths', () {
    expect(() => ArchiveGuard.validate([ArchiveFile.bytes('/tmp/a', [1])]), throwsFormatException);
    expect(() => ArchiveGuard.validate([ArchiveFile.bytes(r'C:\foo.txt', [1])]), throwsFormatException);
  });

  test('blocks symbolic links', () {
    expect(() => ArchiveGuard.validate([ArchiveFile.symlink('shortcut', '../../outside')]), throwsFormatException);
  });

  test('blocks duplicate file names', () {
    expect(() => ArchiveGuard.validate([
      ArchiveFile.bytes('data.txt', [1]), ArchiveFile.bytes('data.txt', [2]),
    ]), throwsFormatException);
  });
  test('rejects a file used as a parent directory, in either order', () {
    final conflict = [
      ArchiveFile.bytes('records', [1, 2]),
      ArchiveFile.bytes('records/2026/report.txt', [3]),
    ];
    expect(() => ArchiveGuard.validate(conflict), throwsFormatException);
    expect(() => ArchiveGuard.validate(conflict.reversed),
        throwsFormatException);
  });

  test('rejects directory entries nested under a regular file', () {
    expect(() => ArchiveGuard.validate([
      ArchiveFile.bytes('pictures', [1]),
      ArchiveFile.directory('pictures/holidays/'),
    ]), throwsFormatException);
  });

  test('rejects control characters in ZIP entry names', () {
    for (final name in ['bad\nname.txt', 'bad\tname.txt', 'bad\u007fname.txt']) {
      expect(() => ArchiveGuard.validate([
        ArchiveFile.bytes(name, [1]),
      ]), throwsFormatException);
    }
  });

  test('allows nested directories and files when no collision exists', () {
    ArchiveGuard.validate([
      ArchiveFile.directory('records/'),
      ArchiveFile.directory('records/2026/'),
      ArchiveFile.bytes('records/2026/report.txt', [3]),
      ArchiveFile.bytes('records/summary.txt', [4]),
    ]);
  });


  test('rejects case-insensitive file collisions', () {
    expect(() => ArchiveGuard.validate([
      ArchiveFile.bytes('Reports/Year.csv', [1]),
      ArchiveFile.bytes('reports/year.csv', [2]),
    ]), throwsFormatException);
  });

  test('rejects non-portable Windows device names and punctuation', () {
    for (final name in ['CON.txt', 'folder/NUL', 'report?.txt',
                        'folder/trailing. ', 'folder/name:bad.txt']) {
      expect(() => ArchiveGuard.validate([
        ArchiveFile.bytes(name, [1]),
      ]), throwsFormatException);
    }
  });

  test('rejects unreasonably long entry paths', () {
    expect(() => ArchiveGuard.validate([
      ArchiveFile.bytes('${List.filled(ArchiveGuard.maxPathCharacters + 1, 'a').join()}.txt', [1]),
    ]), throwsFormatException);
  });

}
