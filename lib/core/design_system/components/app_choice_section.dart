import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../foundations/app_colors.dart';
import '../foundations/app_icons.dart';
import '../foundations/app_space.dart';
import '../foundations/app_text.dart';
import '../foundations/platform_widget.dart';

class AppChoice<T> {
  const AppChoice(this.value, this.label, {this.detail});

  final T value;
  final String label;
  final String? detail;
}

/// A titled single-choice list; a box widget, so place it in a sliver adapter.
class AppChoiceSection<T> extends PlatformWidget {
  const AppChoiceSection({
    super.key,
    required this.header,
    required this.choices,
    required this.selected,
    required this.onChanged,
    this.keyPrefix = 'choice',
    this.onReselected,
  });

  final String header;
  final List<AppChoice<T>> choices;
  final T selected;
  final ValueChanged<T> onChanged;
  final String keyPrefix;

  /// Called when the row that is already selected is tapped.
  final VoidCallback? onReselected;

  void _select(T value) {
    if (value == selected) {
      onReselected?.call();
      return;
    }
    HapticFeedback.selectionClick();
    onChanged(value);
  }

  Widget? _detail(AppChoice<T> choice) {
    final detail = choice.detail;
    return detail == null ? null : Text(detail, style: AppText.footnote);
  }

  @override
  Widget buildCupertino(BuildContext context) {
    return CupertinoListSection.insetGrouped(
      backgroundColor: Colors.transparent,
      header: Text(header),
      hasLeading: false,
      dividerMargin: AppSpace.s16,
      additionalDividerMargin: 0,
      children: [
        for (final choice in choices)
          Semantics(
            selected: choice.value == selected,
            inMutuallyExclusiveGroup: true,
            child: CupertinoListTile(
              key: ValueKey('$keyPrefix-${choice.value}'),
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpace.s16,
                vertical: AppSpace.s8,
              ),
              title: Text(choice.label, style: AppText.body),
              subtitle: _detail(choice),
              trailing: choice.value == selected
                  ? const AppIcon(AppIcons.check, color: AppColors.ink)
                  : null,
              onTap: () => _select(choice.value),
            ),
          ),
      ],
    );
  }

  @override
  Widget buildMaterial(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.page,
            AppSpace.s16,
            AppSpace.page,
            AppSpace.s4,
          ),
          child: Text(
            header,
            style: AppText.footnote.copyWith(color: AppColors.textSecondary),
          ),
        ),
        for (final choice in choices)
          ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: AppSpace.page,
            ),
            key: ValueKey('$keyPrefix-${choice.value}'),
            selected: choice.value == selected,
            title: Text(choice.label, style: AppText.body),
            subtitle: _detail(choice),
            trailing: choice.value == selected
                ? const AppIcon(AppIcons.check, color: AppColors.ink)
                : null,
            onTap: () => _select(choice.value),
          ),
      ],
    );
  }
}
