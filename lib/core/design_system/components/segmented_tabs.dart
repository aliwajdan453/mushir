import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../foundations/app_colors.dart';
import '../foundations/app_space.dart';
import '../foundations/app_text.dart';
import '../foundations/platform_widget.dart';

class SegmentOption<T> {
  const SegmentOption(this.value, this.label);
  final T value;
  final String label;
}

class SegmentedTabs<T extends Object> extends PlatformWidget {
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

  void _change(T value) {
    if (value == selected) return;
    HapticFeedback.selectionClick();
    onChanged(value);
  }

  void _changeNullable(T? value) {
    if (value != null) _change(value);
  }

  @override
  Widget buildCupertino(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: CupertinoSlidingSegmentedControl<T>(
        groupValue: selected,
        backgroundColor: AppColors.fill,
        thumbColor: AppColors.surface,
        onValueChanged: _changeNullable,
        children: {
          for (final option in options)
            option.value: _SegmentLabel(
              key: ValueKey('$keyPrefix-${option.label}'),
              label: option.label,
              selected: option.value == selected,
            ),
        },
      ),
    );
  }

  @override
  Widget buildMaterial(BuildContext context) {
    return SegmentedButton<T>(
      showSelectedIcon: false,
      expandedInsets: EdgeInsets.zero,
      selected: {selected},
      onSelectionChanged: (values) => _change(values.first),
      style: SegmentedButton.styleFrom(
        backgroundColor: AppColors.fill,
        foregroundColor: AppColors.ink,
        selectedBackgroundColor: AppColors.ink,
        selectedForegroundColor: AppColors.onDark,
        side: BorderSide.none,
        minimumSize: const Size(0, AppSpace.minTarget),
        textStyle: AppText.label,
      ),
      segments: [
        for (final option in options)
          ButtonSegment<T>(
            value: option.value,
            label: _SegmentLabel(
              key: ValueKey('$keyPrefix-${option.label}'),
              label: option.label,
              selected: option.value == selected,
              onInk: option.value == selected,
            ),
          ),
      ],
    );
  }
}

class _SegmentLabel extends StatelessWidget {
  const _SegmentLabel({
    super.key,
    required this.label,
    required this.selected,
    this.onInk = false,
  });

  final String label;
  final bool selected;
  final bool onInk;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.s8),
      child: Text(
        label,
        textAlign: TextAlign.center,
        overflow: TextOverflow.ellipsis,
        style: AppText.label.copyWith(
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          color: onInk ? AppColors.onDark : AppColors.ink,
        ),
      ),
    );
  }
}
