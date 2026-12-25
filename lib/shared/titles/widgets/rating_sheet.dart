import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/components/app_sheet.dart';
import '../../../core/design_system/components/app_text_area.dart';
import '../../../core/design_system/components/primary_button.dart';
import '../../../core/design_system/components/size_fade.dart';
import '../../../core/design_system/components/star_rating.dart';
import '../../../core/design_system/foundations/app_space.dart';
import '../../../core/design_system/foundations/app_text.dart';
import '../../../core/router/overlay_navigation.dart';

typedef RatingResult = ({int? rating, String? review});

/// The prompt that matches a rating, without the "(optional)" suffix.
String reviewPrompt(int? rating) => switch (rating) {
  1 || 2 => "What didn't you like?",
  4 || 5 => 'What did you like?',
  _ => 'What did you think?',
};

/// Returns the result on Save, or null if dismissed (nothing is saved).
Future<RatingResult?> showRatingSheet(
  BuildContext context, {
  required String title,
  required int? rating,
  required String? review,
}) {
  return showAppSheet<RatingResult>(
    context,
    builder: (_, controller) => _RatingSheet(
      controller: controller,
      title: title,
      rating: rating,
      review: review,
    ),
  );
}

class _RatingSheet extends StatefulWidget {
  const _RatingSheet({
    required this.controller,
    required this.title,
    required this.rating,
    required this.review,
  });

  final ScrollController controller;
  final String title;
  final int? rating;
  final String? review;

  @override
  State<_RatingSheet> createState() => _RatingSheetState();
}

class _RatingSheetState extends State<_RatingSheet> {
  late final TextEditingController _text = TextEditingController(
    text: widget.review,
  );
  late int? _rating = widget.rating;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _setRating(int? value) => setState(() => _rating = value);

  void _save() {
    final text = _text.text.trim();
    context.dismissOverlay<RatingResult>((
      rating: _rating,
      review: text.isEmpty ? null : text,
    ));
  }

  bool _showsReview(bool hadMarks) =>
      hadMarks || _rating != null || _text.text.trim().isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final hadMarks =
        widget.rating != null || (widget.review?.trim().isNotEmpty ?? false);
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        controller: widget.controller,
        padding: const EdgeInsets.fromLTRB(
          AppSpace.page,
          AppSpace.s8,
          AppSpace.page,
          AppSpace.s24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.title,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppText.heading,
            ),
            const SizedBox(height: AppSpace.s4),
            const Text(
              'Rate this title',
              textAlign: TextAlign.center,
              style: AppText.subhead,
            ),
            const SizedBox(height: AppSpace.s12),
            Center(
              child: StarRating(rating: _rating, onChanged: _setRating),
            ),
            ListenableBuilder(
              listenable: _text,
              builder: (context, section) =>
                  SizeFade(child: _showsReview(hadMarks) ? section : null),
              child: _ReviewSection(
                prompt: '${reviewPrompt(_rating)} (optional)',
                controller: _text,
                onSave: _save,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReviewSection extends StatelessWidget {
  const _ReviewSection({
    required this.prompt,
    required this.controller,
    required this.onSave,
  });

  final String prompt;
  final TextEditingController controller;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: AppSpace.s12),
        ExcludeSemantics(child: Text(prompt, style: AppText.subhead)),
        const SizedBox(height: AppSpace.s8),
        AppTextArea(
          key: const ValueKey('review-field'),
          controller: controller,
          semanticLabel: prompt,
          maxLength: 1000,
        ),
        const SizedBox(height: AppSpace.s12),
        PrimaryButton(
          key: const ValueKey('rating-save'),
          label: 'Save',
          onPressed: onSave,
        ),
      ],
    );
  }
}
