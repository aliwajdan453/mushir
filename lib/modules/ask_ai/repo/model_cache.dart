import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

/// The engine names caches `<modelFile>_...`; an uninstall leaves them behind.
Future<void> deleteModelCaches(Directory directory, String modelFile) async {
  await for (final entry in directory.list(followLinks: false)) {
    if (entry is! File || !p.basename(entry.path).startsWith('${modelFile}_')) {
      continue;
    }
    try {
      await entry.delete();
    } on FileSystemException catch (error) {
      debugPrint('Ask AI could not delete a model cache: $error');
    }
  }
}
