import 'package:material_ui/material_ui.dart';

import '../foundations/app_colors.dart';
import '../foundations/app_space.dart';
import '../foundations/app_text.dart';

class SearchField extends StatelessWidget {
  const SearchField({
    super.key,
    required this.controller,
    required this.onChanged,
    required this.hint,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final String hint;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      onChanged: onChanged,
      cursorColor: AppColors.ink,
      textInputAction: TextInputAction.search,
      style: AppText.body,
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: AppText.body.copyWith(color: AppColors.textSecondary),
        prefixIcon: const Icon(
          Icons.search_rounded,
          color: AppColors.textSecondary,
        ),
        suffixIcon: ListenableBuilder(
          listenable: controller,
          builder: (context, _) => controller.text.isEmpty
              ? const SizedBox.shrink()
              : IconButton(
                  tooltip: 'Clear search',
                  onPressed: () {
                    controller.clear();
                    onChanged('');
                  },
                  icon: const Icon(
                    Icons.cancel_rounded,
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
          borderRadius: BorderRadius.circular(AppRadius.control),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }
}
