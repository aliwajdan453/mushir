import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/components/app_menu_button.dart';
import '../../../core/design_system/components/app_spinner.dart';
import '../../../core/design_system/foundations/app_icons.dart';
import '../../../core/design_system/foundations/app_space.dart';
import '../view_models/backup.dart';
import 'backup_actions.dart';

enum _BackupMenu { export, import }

/// Top-bar menu with Export data and Import data; a spinner while one runs.
class BackupMenuButton extends ConsumerWidget {
  const BackupMenuButton({super.key});

  void _onSelected(BuildContext context, WidgetRef ref, _BackupMenu item) {
    switch (item) {
      case _BackupMenu.export:
        unawaited(exportBackup(context, ref));
      case _BackupMenu.import:
        unawaited(importBackup(context, ref));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(backupProvider)) {
      return const SizedBox.square(
        dimension: AppSpace.minTarget,
        child: Center(child: AppSpinner()),
      );
    }
    return AppMenuButton<_BackupMenu>(
      icon: AppIcons.more,
      tooltip: 'More',
      items: const [
        AppMenuItem(value: _BackupMenu.export, label: 'Export data'),
        AppMenuItem(value: _BackupMenu.import, label: 'Import data'),
      ],
      onSelected: (item) => _onSelected(context, ref, item),
    );
  }
}
