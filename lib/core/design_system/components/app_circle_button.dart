import 'package:material_ui/material_ui.dart';

import '../foundations/app_colors.dart';
import '../foundations/app_icons.dart';
import '../foundations/app_motion.dart';
import '../foundations/app_space.dart';
import 'pressable.dart';

/// Round button over artwork. Pass `selected` to make it a toggle.
class AppCircleButton extends StatelessWidget {
  const AppCircleButton({
    super.key,
    required this.icon,
    required this.semanticLabel,
    required this.onPressed,
    this.selectedIcon,
    this.selected,
  });

  final AppIconData icon;
  final String semanticLabel;
  final VoidCallback? onPressed;

  /// Shown while `selected` is true; falls back to `icon`.
  final AppIconData? selectedIcon;
  final bool? selected;

  static const _radius = BorderRadius.all(
    Radius.circular(AppSpace.minTarget / 2),
  );

  static Widget _scale(Widget child, Animation<double> animation) =>
      ScaleTransition(scale: animation, child: child);

  @override
  Widget build(BuildContext context) {
    final on = selected ?? false;
    final shown = on ? selectedIcon ?? icon : icon;
    return Pressable(
      semanticLabel: semanticLabel,
      selected: selected,
      haptic: selected != null,
      pressedScale: 0.9,
      inkRadius: _radius,
      onTap: onPressed,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          color: AppColors.backButtonFill,
          shape: BoxShape.circle,
        ),
        child: SizedBox(
          width: AppSpace.minTarget,
          height: AppSpace.minTarget,
          child: AnimatedSwitcher(
            duration: AppMotion.of(context, AppMotion.quick),
            transitionBuilder: _scale,
            child: AppIcon(
              shown,
              key: ValueKey(on),
              size: selected == null ? 20 : 24,
              color: onPressed == null
                  ? AppColors.textSecondary
                  : AppColors.ink,
            ),
          ),
        ),
      ),
    );
  }
}
