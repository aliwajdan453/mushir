import 'package:material_ui/material_ui.dart';

abstract final class AppMotion {
  static const quick = Duration(milliseconds: 160);
  static const medium = Duration(milliseconds: 280);
  static const page = Duration(milliseconds: 350);
  static const press = Duration(milliseconds: 90);
  static const snackbar = Duration(seconds: 5);
  static const shimmer = Duration(milliseconds: 1200);
  static const installReveal = Duration(milliseconds: 400);
  static const searchDebounce = Duration(milliseconds: 250);
  static const thinkingSweep = Duration(milliseconds: 1800);
  static const curve = Curves.easeOutCubic;
  static const overshoot = Curves.easeOutBack;

  static Duration of(BuildContext context, Duration d) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : d;
}
