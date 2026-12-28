import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../foundations/app_colors.dart';
import '../foundations/app_icons.dart';
import '../foundations/app_space.dart';
import '../foundations/app_text.dart';
import '../foundations/platform_widget.dart';
import 'pressable.dart';

/// A trailing icon button on a choice row; a null [onPressed] disables it.
class AppChoiceAction {
  const AppChoiceAction({
    required this.icon,
    required this.semanticLabel,
    required this.onPressed,
    this.key,
  });

  final AppIconData icon;
  final String semanticLabel;
  final VoidCallback? onPressed;
  final Key? key;
}

class AppChoice<T> {
  const AppChoice(this.value, this.label, {this.detail, this.action});

  final T value;
  final String label;
  final String? detail;
  final AppChoiceAction? action;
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

  Widget? _detail(AppChoice<T> choice, {bool pad = false}) {
    final detail = choice.detail;
    if (detail == null) return null;
    final text = Text(detail, style: AppText.footnote);
    if (!pad || choice.action == null) return text;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.s8),
      child: text,
    );
  }

  Widget? _trailing(AppChoice<T> choice, {required bool reserveActionSlot}) {
    final isSelected = choice.value == selected;
    if (!reserveActionSlot) {
      return isSelected
          ? const AppIcon(AppIcons.check, color: AppColors.ink)
          : null;
    }
    return _ChoiceTrailing(selected: isSelected, action: choice.action);
  }

  // The 44 pt action sets the row height, so its rows drop their own padding.
  Widget _title(AppChoice<T> choice) {
    final title = Text(choice.label, style: AppText.body);
    if (choice.action == null) return title;
    return Padding(
      padding: EdgeInsets.only(
        top: AppSpace.s8,
        bottom: choice.detail == null ? AppSpace.s8 : 0,
      ),
      child: title,
    );
  }

  @override
  Widget buildCupertino(BuildContext context) {
    final reserveActionSlot = choices.any((c) => c.action != null);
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
              padding: EdgeInsets.symmetric(
                horizontal: AppSpace.s16,
                vertical: choice.action == null ? AppSpace.s8 : 0,
              ),
              title: _title(choice),
              subtitle: _detail(choice, pad: true),
              trailing: _trailing(choice, reserveActionSlot: reserveActionSlot),
              onTap: () => _select(choice.value),
            ),
          ),
      ],
    );
  }

  @override
  Widget buildMaterial(BuildContext context) {
    final reserveActionSlot = choices.any((c) => c.action != null);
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
            trailing: _trailing(choice, reserveActionSlot: reserveActionSlot),
            onTap: () => _select(choice.value),
          ),
      ],
    );
  }
}

class _ChoiceTrailing extends StatelessWidget {
  const _ChoiceTrailing({required this.selected, required this.action});

  final bool selected;
  final AppChoiceAction? action;

  @override
  Widget build(BuildContext context) {
    final action = this.action;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Fixed slots keep the check in one place whether or not it shows.
        SizedBox(
          width: AppSpace.s24,
          child: selected
              ? const AppIcon(AppIcons.check, color: AppColors.ink)
              : null,
        ),
        if (action == null)
          const SizedBox(width: AppSpace.minTarget)
        else
          SizedBox(
            width: AppSpace.minTarget,
            height: AppSpace.minTarget,
            child: _ChoiceActionButton(action: action),
          ),
      ],
    );
  }
}

class _ChoiceActionButton extends StatelessWidget {
  const _ChoiceActionButton({required this.action});

  final AppChoiceAction action;

  static void _absorbTap() {}

  @override
  Widget build(BuildContext context) {
    final enabled = action.onPressed != null;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      child: Pressable(
        key: action.key,
        onTap: action.onPressed,
        semanticLabel: action.semanticLabel,
        // A no-op tap stops a disabled action from selecting the row.
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: enabled ? null : _absorbTap,
          child: Center(
            child: AppIcon(
              action.icon,
              size: AppSpace.s20,
              color: enabled ? AppColors.textSecondary : AppColors.placeholder,
            ),
          ),
        ),
      ),
    );
  }
}
