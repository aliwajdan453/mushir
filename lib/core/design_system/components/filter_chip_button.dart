import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../foundations/app_colors.dart';
import '../foundations/app_motion.dart';
import '../foundations/app_space.dart';
import '../foundations/app_text.dart';
import '../foundations/platform_widget.dart';
import 'pressable.dart';

class FilterPill extends PlatformWidget {
  const FilterPill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  TextStyle get _style => AppText.callout.copyWith(
    fontWeight: FontWeight.w600,
    color: selected ? AppColors.onDark : AppColors.ink,
  );

  @override
  Widget buildCupertino(BuildContext context) {
    return Pressable(
      semanticLabel: label,
      selected: selected,
      haptic: !selected,
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppSpace.minTarget),
        child: Center(
          widthFactor: 1,
          child: AnimatedContainer(
            duration: AppMotion.of(context, AppMotion.quick),
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpace.s16,
              vertical: AppSpace.s8,
            ),
            decoration: BoxDecoration(
              color: selected ? AppColors.ink : AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadius.pill),
            ),
            child: Text(label, style: _style),
          ),
        ),
      ),
    );
  }

  void _select(bool _) {
    if (!selected) HapticFeedback.selectionClick();
    onTap();
  }

  @override
  Widget buildMaterial(BuildContext context) {
    return FilterChip(
      label: Text(label),
      labelStyle: _style,
      selected: selected,
      showCheckmark: false,
      selectedColor: AppColors.ink,
      backgroundColor: AppColors.surface,
      side: BorderSide.none,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      onSelected: _select,
    );
  }
}
