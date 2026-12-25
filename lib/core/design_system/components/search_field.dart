import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../foundations/app_colors.dart';
import '../foundations/app_icons.dart';
import '../foundations/app_space.dart';
import '../foundations/app_text.dart';
import '../foundations/platform_widget.dart';

class SearchField extends PlatformWidget {
  const SearchField({
    super.key,
    required this.controller,
    required this.onChanged,
    required this.hint,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final String hint;

  static const _hintStyle = TextStyle(
    fontFamily: 'PlusJakartaSans',
    fontSize: 16,
    height: 1.45,
    letterSpacing: -0.1,
    color: AppColors.textSecondary,
  );

  void _clear() {
    controller.clear();
    onChanged('');
  }

  @override
  Widget buildCupertino(BuildContext context) {
    return CupertinoSearchTextField(
      controller: controller,
      onChanged: onChanged,
      onSuffixTap: _clear,
      placeholder: hint,
      placeholderStyle: _hintStyle,
      style: AppText.body,
      backgroundColor: AppColors.fill,
      itemColor: AppColors.textSecondary,
      cursorColor: AppColors.ink,
      prefixIcon: const AppIcon(AppIcons.search),
      suffixIcon: Icon(AppIcons.clear.cupertino, semanticLabel: 'Clear search'),
    );
  }

  @override
  Widget buildMaterial(BuildContext context) {
    return TextField(
      controller: controller,
      onChanged: onChanged,
      cursorColor: AppColors.ink,
      textInputAction: TextInputAction.search,
      style: AppText.body,
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: _hintStyle,
        prefixIcon: const AppIcon(
          AppIcons.search,
          color: AppColors.textSecondary,
        ),
        suffixIcon: ListenableBuilder(
          listenable: controller,
          builder: (context, _) => controller.text.isEmpty
              ? const SizedBox.shrink()
              : IconButton(
                  tooltip: 'Clear search',
                  onPressed: _clear,
                  icon: const AppIcon(
                    AppIcons.clear,
                    size: 20,
                    color: AppColors.textSecondary,
                  ),
                ),
        ),
        filled: true,
        fillColor: AppColors.fill,
        constraints: const BoxConstraints(minHeight: AppSpace.minTarget),
        contentPadding: const EdgeInsets.symmetric(
          vertical: AppSpace.s12,
          horizontal: AppSpace.s12,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.pill),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }
}
