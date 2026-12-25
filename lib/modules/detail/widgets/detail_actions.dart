import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/components/app_message.dart';
import '../../../core/design_system/components/primary_button.dart';
import '../../../core/design_system/components/star_rating.dart';
import '../../../core/design_system/foundations/app_icons.dart';
import '../../../core/design_system/foundations/app_motion.dart';
import '../../../core/design_system/foundations/app_space.dart';
import '../../../core/design_system/foundations/app_text.dart';
import '../../../shared/titles/models/title_view.dart';
import '../../../shared/titles/view_models/marks.dart';
import '../../../shared/titles/widgets/rating_sheet.dart';
import 'review_card.dart';

/// Runs a mark write and shows one message if it fails.
Future<void> runMark(
  BuildContext context,
  Future<void> Function() action,
) async {
  try {
    await action();
  } catch (_) {
    if (context.mounted) {
      showAppMessage(context, 'Could not save that. Try again.');
    }
  }
}

class DetailActions extends ConsumerWidget {
  const DetailActions({super.key, required this.title});

  final TitleView title;

  Future<void> _review(BuildContext context, WidgetRef ref) async {
    final result = await showRatingSheet(
      context,
      title: title.title,
      rating: title.rating,
      review: title.review,
    );
    if (result == null || !context.mounted) return;
    await runMark(
      context,
      () => ref
          .read(marksProvider.notifier)
          .rateAndReview(
            title.id,
            title.type,
            rating: result.rating,
            review: result.review,
          ),
    );
  }

  Future<void> _toggle(BuildContext context, Future<void> Function() action) {
    HapticFeedback.selectionClick();
    return runMark(context, action);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final marks = ref.read(marksProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _MarkButton(
                  buttonKey: const ValueKey('detail-watched'),
                  label: title.watched ? 'Watched' : 'Mark watched',
                  on: title.watched,
                  onPressed: () => _toggle(
                    context,
                    () =>
                        marks.setWatched(title.id, title.type, !title.watched),
                  ),
                ),
              ),
              const SizedBox(width: AppSpace.s12),
              Expanded(
                child: _MarkButton(
                  buttonKey: const ValueKey('detail-pass'),
                  label: 'Not interested',
                  on: title.notInterested,
                  onPressed: () => _toggle(
                    context,
                    () => marks.setNotInterested(
                      title.id,
                      title.type,
                      !title.notInterested,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpace.s20),
        const Text('Your rating', style: AppText.headline),
        const SizedBox(height: AppSpace.s4),
        // The glyph is inset inside its 48 pt target; pull it to the margin.
        Transform.translate(
          offset: const Offset(-12, 0),
          child: StarRating(
            rating: title.rating,
            onChanged: (value) => runMark(
              context,
              () => marks.setRating(title.id, title.type, value),
            ),
          ),
        ),
        if (title.rating != null || title.review != null) ...[
          const SizedBox(height: AppSpace.s12),
          ReviewCard(
            rating: title.rating,
            review: title.review,
            onTap: () => _review(context, ref),
          ),
        ],
      ],
    );
  }
}

/// Cross-fades the button when its mark flips.
class _MarkButton extends StatelessWidget {
  const _MarkButton({
    required this.buttonKey,
    required this.label,
    required this.on,
    required this.onPressed,
  });

  final Key buttonKey;
  final String label;
  final bool on;
  final VoidCallback onPressed;

  // The default layout shrinks the button to its label.
  static Widget _fill(Widget? current, List<Widget> previous) =>
      Stack(fit: StackFit.expand, children: [...previous, ?current]);

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: AppMotion.of(context, AppMotion.quick),
      switchInCurve: AppMotion.curve,
      layoutBuilder: _fill,
      child: KeyedSubtree(
        key: ValueKey(on),
        child: PrimaryButton(
          key: buttonKey,
          label: label,
          icon: on ? AppIcons.check : null,
          filled: on,
          onPressed: onPressed,
        ),
      ),
    );
  }
}
