import 'dart:io';

import 'package:flutter/services.dart';

/// Presents concise and actionable errors without exposing internal paths
/// or low-level archive decoder diagnostics to the user.
class ZipEaseErrorMessages {
  static String describe(Object error) {
    if (error is FormatException) {
      return error.message;
    }

    if (error is FileSystemException) {
      final code = error.osError?.errorCode;
      if (code == 28) {
        return 'Not enough storage space. Free up space and try again.';
      }
      if (code == 13 || code == 1) {
        return 'File access was denied. Choose a file or folder you can access.';
      }
      return 'Unable to read or save the file. Check storage space and file access.';
    }

    if (error is PlatformException) {
      final detail = (error.message ?? '').toLowerCase();
      if (detail.contains('permission') || detail.contains('denied')) {
        return 'File access was denied. Choose a file or folder you can access.';
      }
      return error.message?.trim().isNotEmpty == true
          ? error.message!.trim()
          : 'Unable to open the selected ZIP. Try choosing the file again.';
    }

    final detail = error.toString().toLowerCase();
    if (detail.contains('password') || detail.contains('decrypt')) {
      return 'Unable to unlock this ZIP. Check the password and try again.';
    }
    if (detail.contains('invalid zip') || detail.contains('invalid archive') ||
        detail.contains('central directory') || detail.contains('corrupt') ||
        detail.contains('checksum') || detail.contains('crc')) {
      return 'This ZIP may be damaged or invalid. Try another copy of the archive.';
    }
    if (detail.contains('unsupported') || detail.contains('7z') ||
        detail.contains('rar')) {
      return 'This archive format or compression method is not supported.';
    }
    return 'Could not complete the operation. Check the ZIP file, password, or available storage.';
  }
}
