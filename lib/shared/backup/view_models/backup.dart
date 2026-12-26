import 'dart:ui';

import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../onboarding/view_models/onboarding.dart';
import '../../titles/view_models/marks.dart';
import '../models/backup_codec.dart';
import '../models/backup_data.dart';
import '../providers/backup_providers.dart';

part '../../../generated/shared/backup/view_models/backup.g.dart';

/// State is true while an export or import is running.
@Riverpod(keepAlive: true)
class Backup extends _$Backup {
  @override
  bool build() => false;

  /// Builds the file and opens the share sheet; returns when it closes.
  Future<void> export(Rect origin) => _busy(() async {
    final repo = await ref.read(backupRepositoryProvider.future);
    final data = await repo.collect();
    final bytes = await encodeBackup(data);
    await ref
        .read(backupFilesProvider)
        .share(backupFileName(data.exportedAt), bytes, origin);
  });

  /// Lets the user pick a file and validates all of it; null if they cancel.
  Future<BackupData?> choose() => _busy(() async {
    final bytes = await ref.read(backupFilesProvider).pick();
    return bytes == null ? null : decodeBackup(bytes);
  });

  Future<BackupResult> import(
    BackupData data, {
    bool forceOnboardingDone = false,
  }) => _busy(() async {
    final repo = await ref.read(backupRepositoryProvider.future);
    final result = await repo.apply(
      data,
      forceOnboardingDone: forceOnboardingDone,
    );
    if (result.changedMarks.isNotEmpty) {
      ref.read(marksProvider.notifier).publish(result.changedMarks);
    }
    if (result.onboardingSet) ref.read(onboardingProvider.notifier).markDone();
    return result;
  });

  Future<T> _busy<T>(Future<T> Function() run) async {
    state = true;
    try {
      return await run();
    } finally {
      if (ref.mounted) state = false;
    }
  }
}
