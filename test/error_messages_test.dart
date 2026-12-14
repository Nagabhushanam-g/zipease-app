import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zipease/services/error_messages.dart';

void main() {
  test('preserves actionable archive validation messages', () {
    expect(
      ZipEaseErrorMessages.describe(const FormatException('ZIP exceeds 1 GiB limit.')),
      'ZIP exceeds 1 GiB limit.',
    );
  });

  test('explains disk full errors', () {
    final error = FileSystemException('write failed', 'private-file',
        OSError('No space left on device', 28));
    expect(ZipEaseErrorMessages.describe(error), contains('storage space'));
    expect(ZipEaseErrorMessages.describe(error), isNot(contains('private-file')));
  });

  test('explains file permission failures', () {
    final error = FileSystemException('open failed', 'private-file',
        OSError('Permission denied', 13));
    expect(ZipEaseErrorMessages.describe(error), contains('access was denied'));
  });

  test('helps users with wrong passwords and invalid ZIPs', () {
    expect(ZipEaseErrorMessages.describe(Exception('Wrong password')),
        contains('Check the password'));
    expect(ZipEaseErrorMessages.describe(Exception('Invalid ZIP central directory')),
        contains('damaged or invalid'));
  });

  test('handles Android platform file picker errors', () {
    expect(
      ZipEaseErrorMessages.describe(const PlatformException(
          code: 'file_denied', message: 'Permission denied')),
      contains('access was denied'),
    );
  });

  test('uses a generic fallback for unknown errors', () {
    expect(ZipEaseErrorMessages.describe(StateError('unexpected')),
        contains('Could not complete'));
  });
}
