import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/foundations/app_colors.dart';

/// The native splash mark: same canvas, size and centre, ignoring safe areas.
class LaunchMark extends StatelessWidget {
  const LaunchMark({super.key});

  static const double size = 160;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: ColoredBox(
        color: AppColors.canvas,
        child: SizedBox.expand(
          child: Center(
            child: Image.asset(
              'assets/branding/launch_mark.png',
              key: const ValueKey('launch-mark-image'),
              width: size,
              height: size,
              filterQuality: FilterQuality.high,
            ),
          ),
        ),
      ),
    );
  }
}
