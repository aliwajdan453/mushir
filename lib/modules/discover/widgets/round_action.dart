import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/components/pressable.dart';
import '../../../core/design_system/foundations/app_colors.dart';
import '../../../core/design_system/foundations/app_space.dart';
import '../../../core/design_system/foundations/app_text.dart';

class RoundAction extends StatelessWidget {
  const RoundAction({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.filled = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;
  final bool filled;

  void _press() {
    HapticFeedback.selectionClick();
    onPressed();
  }

  @override
  Widget build(BuildContext context) {
    return Pressable(
      semanticLabel: label,
      pressedScale: 0.94,
      onTap: _press,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: filled ? AppColors.ink : AppColors.surface,
              shape: BoxShape.circle,
            ),
            child: Icon(
              icon,
              color: filled ? AppColors.onDark : AppColors.ink,
              size: 26,
            ),
          ),
          const SizedBox(height: AppSpace.s4),
          MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.5,
            child: Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 2,
              style: AppText.caption,
            ),
          ),
        ],
      ),
    );
  }
}
