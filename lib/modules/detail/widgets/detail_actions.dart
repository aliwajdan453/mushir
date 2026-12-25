import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/components/primary_button.dart';
import '../../../core/design_system/components/size_fade.dart';
import '../../../core/design_system/components/star_rating.dart';
import '../../../core/design_system/foundations/app_icons.dart';
import '../../../core/design_system/foundations/app_motion.dart';
import '../../../core/design_system/foundations/app_space.dart';
import '../../../core/design_system/foundations/app_text.dart';
import '../../../shared/titles/models/title_view.dart';
import '../../../shared/titles/view_models/marks.dart';
import '../../../shared/titles/widgets/mark_actions.dart';
import 'review_card.dart';

class DetailActions extends ConsumerWidget {
  const DetailActions({super.key, required this.title});

  final TitleView title;

  Future<void> _toggle(BuildContext context, Future<void> Function() action) {
    HapticFeedback.selectionClick();
    return runMark(context, action);
  }

  Future<void> _toggleWatched(BuildContext context, WidgetRef ref) {
    final marks = ref.read(marksProvider.notifier);
    return _toggle(
      context,
      () => marks.setWatched(title.id, title.type, !title.watched),
    );
  }

  Future<void> _toggleNotInterested(BuildContext context, WidgetRef ref) {
    final marks = ref.read(marksProvider.notifier);
    return _toggle(
      context,
      () => marks.setNotInterested(title.id, title.type, !title.notInterested),
    );
  }

  Future<void> _setRating(BuildContext context, WidgetRef ref, int? value) {
    final marks = ref.read(marksProvider.notifier);
    return runMark(context, () => marks.setRating(title.id, title.type, value));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
                  onPressed: () => _toggleWatched(context, ref),
                ),
              ),
              const SizedBox(width: AppSpace.s12),
              Expanded(
                child: _MarkButton(
                  buttonKey: const ValueKey('detail-pass'),
                  label: 'Not interested',
                  on: title.notInterested,
                  onPressed: () => _toggleNotInterested(context, ref),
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
          offset: const Offset(-AppSpace.s12, 0),
          child: StarRating(
            rating: title.rating,
            onChanged: (value) => _setRating(context, ref, value),
          ),
        ),
        SizeFade(
          child: title.rating != null || title.review != null
              ? Padding(
                  padding: const EdgeInsets.only(top: AppSpace.s12),
                  child: ReviewCard(
                    rating: title.rating,
                    review: title.review,
                    onTap: () => rateTitle(context, ref, title),
                  ),
                )
              : null,
        ),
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
