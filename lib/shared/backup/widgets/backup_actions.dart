import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/components/app_dialog.dart';
import '../../../core/design_system/components/app_message.dart';
import '../models/backup_data.dart';
import '../view_models/backup.dart';

String _plural(int n, String one, String many) => '$n ${n == 1 ? one : many}';

String _counts(int titles, int sessions) => [
  if (titles > 0) _plural(titles, 'title', 'titles'),
  if (sessions > 0) _plural(sessions, 'AI session', 'AI sessions'),
].join(' and ');

Rect _origin(BuildContext context) {
  final box = context.findRenderObject();
  if (box is RenderBox && box.hasSize) {
    return box.localToGlobal(Offset.zero) & box.size;
  }
  return (MediaQuery.sizeOf(context).center(Offset.zero)) & const Size(1, 1);
}

/// Opens the share sheet with the backup file; a failure shows a message.
Future<void> exportBackup(BuildContext context, WidgetRef ref) async {
  if (ref.read(backupProvider)) return;
  final origin = _origin(context);
  try {
    await ref.read(backupProvider.notifier).export(origin);
  } catch (_) {
    if (context.mounted) {
      showAppMessage(context, 'Could not export your data. Try again.');
    }
  }
}

/// Picks, confirms and imports a backup. True when something was imported.
/// [firstRun] marks onboarding done and skips the message: the app moves on.
Future<bool> importBackup(
  BuildContext context,
  WidgetRef ref, {
  bool firstRun = false,
}) async {
  if (ref.read(backupProvider)) return false;
  final model = ref.read(backupProvider.notifier);
  try {
    final data = await model.choose();
    if (data == null || !context.mounted) return false;
    if (data.marks.isEmpty && data.sessions.isEmpty) {
      showAppMessage(context, 'That backup has no data in it.');
      return false;
    }
    final confirmed = await showAppConfirm(
      context,
      title: 'Import this backup?',
      message:
          '${_counts(data.marks.length, data.sessions.length)}. '
          'Newer changes on this phone are kept.',
      confirmLabel: 'Import',
      confirmKey: const ValueKey('backup-import-confirm'),
    );
    if (!confirmed || !context.mounted) return false;
    final result = await model.import(data, forceOnboardingDone: firstRun);
    unawaited(HapticFeedback.successNotification());
    if (context.mounted && !firstRun) {
      showAppMessage(
        context,
        result.isEmpty
            ? 'Everything was already up to date'
            : 'Imported ${_counts(result.marks, result.sessions)}',
        failure: false,
      );
    }
    return true;
  } on BackupException catch (e) {
    if (context.mounted) showAppMessage(context, e.message);
  } catch (_) {
    if (context.mounted) {
      showAppMessage(
        context,
        'Could not import that backup. Nothing was changed.',
      );
    }
  }
  return false;
}
