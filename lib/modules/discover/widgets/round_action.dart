import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/components/pressable.dart';
import '../../../core/design_system/foundations/app_colors.dart';
import '../../../core/design_system/foundations/app_icons.dart';
import '../../../core/design_system/foundations/app_space.dart';
import '../../../core/design_system/foundations/app_text.dart';

const _size = 56.0;

class RoundAction extends StatelessWidget {
  const RoundAction({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.filled = false,
  });

  final AppIconData icon;
  final String label;
  final VoidCallback onPressed;
  final bool filled;

  void _press() {
    HapticFeedback.selectionClick();
    onPressed();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Pressable(
          semanticLabel: label,
          pressedScale: 0.9,
          inkRadius: BorderRadius.circular(_size / 2),
          onTap: _press,
          child: Container(
            width: _size,
            height: _size,
            decoration: BoxDecoration(
              color: filled ? AppColors.ink : AppColors.surface,
              shape: BoxShape.circle,
            ),
            child: AppIcon(
              icon,
              color: filled ? AppColors.onDark : AppColors.ink,
              size: 26,
            ),
          ),
        ),
        const SizedBox(height: AppSpace.s4),
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTap: _press,
          child: ExcludeSemantics(
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.5,
              child: Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 2,
                style: AppText.caption,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
