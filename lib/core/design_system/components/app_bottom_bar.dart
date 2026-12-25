import 'package:material_ui/material_ui.dart';

import '../foundations/app_colors.dart';
import '../foundations/platform_widget.dart';
import 'app_bar_material.dart';

/// Bottom bar surface with the safe area: blurred on iOS, solid on Android.
class AppBottomBar extends PlatformWidget {
  const AppBottomBar({super.key, required this.child});

  final Widget child;

  @override
  Widget buildCupertino(BuildContext context) => BarHairline(
    top: true,
    child: BarBlur(child: SafeArea(top: false, child: child)),
  );

  @override
  Widget buildMaterial(BuildContext context) => BarHairline(
    top: true,
    child: ColoredBox(
      color: AppColors.surface,
      child: SafeArea(top: false, child: child),
    ),
  );
}
