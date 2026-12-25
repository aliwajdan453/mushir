import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/foundations/app_colors.dart';
import '../../../core/design_system/foundations/app_icons.dart';

class WatchedBadge extends StatelessWidget {
  const WatchedBadge({super.key, this.size = 20});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: const BoxDecoration(
        color: AppColors.ink,
        shape: BoxShape.circle,
      ),
      child: AppIcon(AppIcons.check, size: size * 0.7, color: AppColors.onDark),
    );
  }
}
