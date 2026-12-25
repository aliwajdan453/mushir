import 'package:material_ui/material_ui.dart';

import '../foundations/app_motion.dart';

void showAppSnack(BuildContext context, String message) {
  final messenger = ScaffoldMessenger.of(context);
  messenger
    ..clearSnackBars()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        duration: AppMotion.snackbar,
        persist: false,
      ),
    );
}
