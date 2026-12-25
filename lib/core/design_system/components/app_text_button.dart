import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../foundations/app_colors.dart';
import '../foundations/app_space.dart';
import '../foundations/app_text.dart';
import '../foundations/platform_widget.dart';

class AppTextButton extends PlatformWidget {
  const AppTextButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.emphasized = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool emphasized;

  static const _target = Size(AppSpace.minTarget, AppSpace.minTarget);

  TextStyle get _style => emphasized
      ? AppText.label.copyWith(fontWeight: FontWeight.w700)
      : AppText.label.copyWith(fontWeight: FontWeight.w500);

  @override
  Widget buildCupertino(BuildContext context) {
    return CupertinoButton(
      onPressed: onPressed,
      minimumSize: _target,
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12),
      child: Text(
        label,
        style: _style.copyWith(
          color: onPressed == null ? AppColors.textSecondary : AppColors.ink,
        ),
      ),
    );
  }

  @override
  Widget buildMaterial(BuildContext context) {
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor: AppColors.ink,
        minimumSize: _target,
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12),
        textStyle: _style,
      ),
      child: Text(label),
    );
  }
}
