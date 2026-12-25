import 'package:material_ui/material_ui.dart';

import '../foundations/app_colors.dart';
import '../foundations/app_motion.dart';
import '../foundations/app_space.dart';
import '../foundations/app_text.dart';
import 'pressable.dart';

class SegmentOption<T> {
  const SegmentOption(this.value, this.label);
  final T value;
  final String label;
}

/// iOS-style segmented control, 44 pt tall.
class SegmentedTabs<T> extends StatelessWidget {
  const SegmentedTabs({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
    this.keyPrefix = 'segment',
  });

  final List<SegmentOption<T>> options;
  final T selected;
  final ValueChanged<T> onChanged;
  final String keyPrefix;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: AppSpace.minTarget),
      padding: const EdgeInsets.all(AppSpace.s4),
      decoration: BoxDecoration(
        color: AppColors.fill,
        borderRadius: BorderRadius.circular(AppRadius.control),
      ),
      child: Row(
        children: [
          for (final option in options)
            Expanded(
              child: Pressable(
                key: ValueKey('$keyPrefix-${option.label}'),
                semanticLabel: option.label,
                selected: option.value == selected,
                haptic: option.value != selected,
                pressedScale: 1,
                onTap: () => onChanged(option.value),
                child: AnimatedContainer(
                  duration: AppMotion.of(context, AppMotion.quick),
                  curve: AppMotion.curve,
                  constraints: const BoxConstraints(
                    minHeight: AppSpace.minTarget - 2 * AppSpace.s4,
                  ),
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8),
                  decoration: BoxDecoration(
                    color: option.value == selected
                        ? AppColors.surface
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(AppRadius.control - 3),
                    boxShadow: option.value == selected
                        ? const [
                            BoxShadow(
                              color: Color(0x14000000),
                              blurRadius: 6,
                              offset: Offset(0, 1),
                            ),
                          ]
                        : null,
                  ),
                  child: Text(
                    option.label,
                    textAlign: TextAlign.center,
                    style: AppText.label.copyWith(
                      fontWeight: option.value == selected
                          ? FontWeight.w700
                          : FontWeight.w500,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
