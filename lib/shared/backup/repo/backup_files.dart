import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';

import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../models/backup_codec.dart';
import '../models/backup_data.dart';

/// The only place the share and picker plugins are used.
abstract class BackupFiles {
  /// Opens the share sheet for [bytes]; returns when it is dismissed.
  Future<void> share(String fileName, Uint8List bytes, Rect origin);

  /// The bytes of a file the user picked; null when they cancelled.
  Future<Uint8List?> pick();
}

class PluginBackupFiles implements BackupFiles {
  @override
  Future<void> share(String fileName, Uint8List bytes, Rect origin) async {
    final dir = await getTemporaryDirectory();
    final file = File(p.join(dir.path, fileName));
    await file.writeAsBytes(bytes, flush: true);
    try {
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'application/json')],
          sharePositionOrigin: origin,
        ),
      );
    } finally {
      if (file.existsSync()) await file.delete();
    }
  }

  @override
  Future<Uint8List?> pick() async {
    final picked = await FilePicker.pickFile();
    if (picked == null) return null;
    final size = await picked.length();
    if (size != null && size > backupMaxBytes) {
      throw const BackupException('That file is too large to be a backup.');
    }
    return picked.readAsBytes();
  }
}
