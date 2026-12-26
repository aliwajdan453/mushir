import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/components/app_spinner.dart';
import '../../../core/design_system/components/app_text_button.dart';
import '../../../core/design_system/foundations/app_space.dart';
import '../view_models/backup.dart';
import 'backup_actions.dart';

/// Onboarding shortcut: restore a backup and skip the picks.
class ImportBackupButton extends ConsumerWidget {
  const ImportBackupButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final busy = ref.watch(backupProvider);
    return SizedBox(
      height: AppSpace.minTarget,
      child: Center(
        child: busy
            ? const AppSpinner()
            : AppTextButton(
                label: 'Import a backup',
                onPressed: () => _import(context, ref),
              ),
      ),
    );
  }

  void _import(BuildContext context, WidgetRef ref) =>
      unawaited(importBackup(context, ref, firstRun: true));
}
