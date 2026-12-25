import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/foundations/app_colors.dart';

/// Small round check used on posters.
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
      child: Icon(
        Icons.check_rounded,
        size: size * 0.7,
        color: AppColors.onDark,
      ),
    );
  }
}
