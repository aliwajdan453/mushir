import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/components/primary_button.dart';
import '../../../core/design_system/components/star_rating.dart';
import '../../../core/design_system/foundations/app_colors.dart';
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
  return showModalBottomSheet<RatingResult>(
    context: context,
    backgroundColor: AppColors.surface,
    showDragHandle: true,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(AppRadius.sheet),
      ),
    ),
    builder: (_) => _RatingSheet(title: title, rating: rating, review: review),
  );
}

class _RatingSheet extends StatefulWidget {
  const _RatingSheet({
    required this.title,
    required this.rating,
    required this.review,
  });

  final String title;
  final int? rating;
  final String? review;

  @override
  State<_RatingSheet> createState() => _RatingSheetState();
}

class _RatingSheetState extends State<_RatingSheet> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.review,
  );
  late int? _rating = widget.rating;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    final text = _controller.text.trim();
    context.dismissOverlay<RatingResult>((
      rating: _rating,
      review: text.isEmpty ? null : text,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.viewInsetsOf(context).bottom;
    final hadMarks =
        widget.rating != null || (widget.review?.trim().isNotEmpty ?? false);
    return Padding(
      padding: EdgeInsets.only(bottom: inset),
      child: SafeArea(
        child: SingleChildScrollView(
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
                child: StarRating(
                  rating: _rating,
                  onChanged: (value) => setState(() => _rating = value),
                ),
              ),
              ListenableBuilder(
                listenable: _controller,
                builder: (context, _) {
                  final show =
                      hadMarks ||
                      _rating != null ||
                      _controller.text.trim().isNotEmpty;
                  if (!show) return const SizedBox.shrink();
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: AppSpace.s12),
                      ExcludeSemantics(
                        child: Text(
                          '${reviewPrompt(_rating)} (optional)',
                          style: AppText.subhead,
                        ),
                      ),
                      const SizedBox(height: AppSpace.s8),
                      Semantics(
                        label: '${reviewPrompt(_rating)} (optional)',
                        child: TextField(
                          key: const ValueKey('review-field'),
                          controller: _controller,
                          minLines: 2,
                          maxLines: 4,
                          maxLength: 1000,
                          keyboardType: TextInputType.multiline,
                          textCapitalization: TextCapitalization.sentences,
                          cursorColor: AppColors.ink,
                          style: AppText.body,
                          decoration: InputDecoration(
                            filled: true,
                            fillColor: AppColors.fill,
                            counterText: '',
                            contentPadding: const EdgeInsets.all(AppSpace.s12),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(
                                AppRadius.control,
                              ),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpace.s12),
                      PrimaryButton(
                        key: const ValueKey('rating-save'),
                        label: 'Save',
                        onPressed: _save,
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
