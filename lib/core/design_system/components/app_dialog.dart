import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../router/overlay_navigation.dart';
import '../foundations/app_colors.dart';
import '../foundations/platform_widget.dart';

/// True only when the user confirms; dismissing returns false.
Future<bool> showAppConfirm(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  String cancelLabel = 'Cancel',
  Key? confirmKey,
  bool destructive = false,
}) async {
  final dialog = _ConfirmDialog(
    title: title,
    message: message,
    confirmLabel: confirmLabel,
    cancelLabel: cancelLabel,
    confirmKey: confirmKey,
    destructive: destructive,
  );
  final result = context.isCupertino
      ? await showCupertinoDialog<bool>(
          context: context,
          builder: (_) => dialog,
        )
      : await showDialog<bool>(context: context, builder: (_) => dialog);
  return result ?? false;
}

class _ConfirmDialog extends PlatformWidget {
  const _ConfirmDialog({
    required this.title,
    required this.message,
    required this.confirmLabel,
    required this.cancelLabel,
    required this.confirmKey,
    required this.destructive,
  });

  final String title;
  final String message;
  final String confirmLabel;
  final String cancelLabel;
  final Key? confirmKey;
  final bool destructive;

  @override
  Widget buildCupertino(BuildContext context) {
    return CupertinoAlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        CupertinoDialogAction(
          onPressed: () => context.dismissOverlay(false),
          child: Text(cancelLabel),
        ),
        CupertinoDialogAction(
          key: confirmKey,
          isDefaultAction: !destructive,
          isDestructiveAction: destructive,
          onPressed: () => context.dismissOverlay(true),
          child: Text(confirmLabel),
        ),
      ],
    );
  }

  @override
  Widget buildMaterial(BuildContext context) {
    return AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => context.dismissOverlay(false),
          child: Text(cancelLabel),
        ),
        TextButton(
          key: confirmKey,
          style: destructive
              ? TextButton.styleFrom(foregroundColor: AppColors.danger)
              : null,
          onPressed: () => context.dismissOverlay(true),
          child: Text(confirmLabel),
        ),
      ],
    );
  }
}
