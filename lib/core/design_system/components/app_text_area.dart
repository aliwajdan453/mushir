import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../foundations/app_colors.dart';
import '../foundations/app_space.dart';
import '../foundations/app_text.dart';
import '../foundations/platform_widget.dart';

/// Multi-line text input with no visible length counter.
class AppTextArea extends PlatformWidget {
  const AppTextArea({
    super.key,
    required this.controller,
    required this.semanticLabel,
    this.minLines = 2,
    this.maxLines = 4,
    this.maxLength,
    this.placeholder,
    this.enabled = true,
  });

  final TextEditingController controller;
  final String semanticLabel;
  final int minLines;
  final int maxLines;
  final int? maxLength;
  final String? placeholder;
  final bool enabled;

  static const _padding = EdgeInsets.all(AppSpace.s12);

  List<TextInputFormatter>? get _formatters =>
      maxLength == null ? null : [LengthLimitingTextInputFormatter(maxLength)];

  @override
  Widget buildCupertino(BuildContext context) {
    return Semantics(
      label: semanticLabel,
      child: CupertinoTextField(
        controller: controller,
        enabled: enabled,
        placeholder: placeholder,
        placeholderStyle: AppText.body.copyWith(color: AppColors.textSecondary),
        minLines: minLines,
        maxLines: maxLines,
        inputFormatters: _formatters,
        keyboardType: TextInputType.multiline,
        textCapitalization: TextCapitalization.sentences,
        cursorColor: AppColors.ink,
        style: AppText.body,
        padding: _padding,
        decoration: const BoxDecoration(
          color: AppColors.fill,
          borderRadius: BorderRadius.all(Radius.circular(AppRadius.control)),
        ),
      ),
    );
  }

  @override
  Widget buildMaterial(BuildContext context) {
    return Semantics(
      label: semanticLabel,
      child: TextField(
        controller: controller,
        enabled: enabled,
        minLines: minLines,
        maxLines: maxLines,
        maxLength: maxLength,
        keyboardType: TextInputType.multiline,
        textCapitalization: TextCapitalization.sentences,
        cursorColor: AppColors.ink,
        style: AppText.body,
        decoration: InputDecoration(
          filled: true,
          fillColor: AppColors.fill,
          counterText: '',
          hintText: placeholder,
          hintStyle: AppText.body.copyWith(color: AppColors.textSecondary),
          contentPadding: _padding,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AppRadius.control),
            borderSide: BorderSide.none,
          ),
        ),
      ),
    );
  }
}
