import 'package:material_ui/material_ui.dart';
import 'package:movies_app/ui/common/pressable.dart';
import 'package:movies_app/ui/theme.dart';

class FilterPill extends StatelessWidget {
  const FilterPill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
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
            child: Text(
              label,
              style: AppText.callout.copyWith(
                fontWeight: FontWeight.w600,
                color: selected ? AppColors.onDark : AppColors.ink,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
