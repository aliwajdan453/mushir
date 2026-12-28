import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../foundations/app_colors.dart';
import '../foundations/app_icons.dart';
import '../foundations/app_space.dart';
import '../foundations/app_text.dart';
import '../foundations/platform_widget.dart';
import 'spring_press.dart';

class PrimaryButton extends PlatformWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.filled = true,
    this.icon,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool filled;
  final AppIconData? icon;

  /// The corner radius of this button, for shapes that sit beside it.
  static double radiusOf(BuildContext context) =>
      context.isCupertino ? AppRadius.control : AppRadius.pill;

  @override
  Widget buildCupertino(BuildContext context) {
    final fg = onPressed == null
        ? AppColors.textSecondary
        : (filled ? AppColors.onDark : AppColors.ink);
    return SpringPress(
      enabled: onPressed != null,
      child: CupertinoButton(
        onPressed: onPressed,
        color: filled ? AppColors.ink : AppColors.surface,
        disabledColor: AppColors.fill,
        borderRadius: const BorderRadius.all(
          Radius.circular(AppRadius.control),
        ),
        minimumSize: const Size(0, AppSpace.s48),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpace.s16,
          vertical: AppSpace.s12,
        ),
        pressedOpacity: 0.85,
        child: _Content(label: label, icon: icon, color: fg),
      ),
    );
  }

  @override
  Widget buildMaterial(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppSpace.s48),
      child: FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: filled ? AppColors.ink : AppColors.surface,
          foregroundColor: filled ? AppColors.onDark : AppColors.ink,
          disabledBackgroundColor: AppColors.fill,
          disabledForegroundColor: AppColors.textSecondary,
          elevation: 0,
          minimumSize: const Size(0, AppSpace.s48),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpace.s16,
            vertical: AppSpace.s12,
          ),
          textStyle: AppText.label,
        ),
        child: _Content(label: label, icon: icon),
      ),
    );
  }
}

class _Content extends StatelessWidget {
  const _Content({required this.label, required this.icon, this.color});

  final String label;
  final AppIconData? icon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final icon = this.icon;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          AppIcon(icon, size: 20, color: color),
          const SizedBox(width: AppSpace.s8),
        ],
        Flexible(
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: color == null ? null : AppText.label.copyWith(color: color),
          ),
        ),
      ],
    );
  }
}
