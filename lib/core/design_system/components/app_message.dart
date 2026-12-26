import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../router/overlay_navigation.dart';
import '../foundations/app_motion.dart';
import '../foundations/platform_widget.dart';

var _alertOpen = false;

/// Snackbar on Android, one native alert at a time on iOS. Buzzes on a failure.
void showAppMessage(
  BuildContext context,
  String message, {
  bool failure = true,
}) {
  if (!context.isCupertino) {
    if (failure) unawaited(HapticFeedback.errorNotification());
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          duration: AppMotion.snackbar,
          persist: false,
        ),
      );
    return;
  }
  if (_alertOpen) return;
  _alertOpen = true;
  if (failure) unawaited(HapticFeedback.errorNotification());
  showCupertinoDialog<void>(
    context: context,
    builder: (_) => _MessageAlert(message: message),
  ).whenComplete(() => _alertOpen = false);
}

void clearAppMessages(BuildContext context) {
  if (context.isCupertino) return;
  ScaffoldMessenger.of(context).clearSnackBars();
}

class _MessageAlert extends StatelessWidget {
  const _MessageAlert({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return CupertinoAlertDialog(
      title: Text(message),
      actions: [
        CupertinoDialogAction(
          key: const Key('message-ok'),
          isDefaultAction: true,
          onPressed: () => context.dismissOverlay<void>(),
          child: const Text('OK'),
        ),
      ],
    );
  }
}
