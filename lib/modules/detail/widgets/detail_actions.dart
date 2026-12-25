import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/components/app_snack.dart';
import '../../../core/design_system/components/primary_button.dart';
import '../../../core/design_system/components/star_rating.dart';
import '../../../core/design_system/foundations/app_space.dart';
import '../../../core/design_system/foundations/app_text.dart';
import '../../../shared/titles/models/title_view.dart';
import '../../../shared/titles/view_models/marks.dart';

/// Watched / not interested toggles and the 5-star rating.
class DetailActions extends ConsumerWidget {
  const DetailActions({super.key, required this.title});

  final TitleView title;

  Future<void> _run(
    BuildContext context,
    Future<void> Function() action,
  ) async {
    try {
      await action();
    } catch (_) {
      if (context.mounted) {
        showAppSnack(context, 'Could not save that. Try again.');
      }
    }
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
                child: PrimaryButton(
                  key: const ValueKey('detail-watched'),
                  label: title.watched ? 'Watched' : 'Mark watched',
                  icon: title.watched ? Icons.check_rounded : null,
                  filled: title.watched,
                  onPressed: () => _run(
                    context,
                    () =>
                        marks.setWatched(title.id, title.type, !title.watched),
                  ),
                ),
              ),
              const SizedBox(width: AppSpace.s12),
              Expanded(
                child: PrimaryButton(
                  key: const ValueKey('detail-pass'),
                  label: 'Not interested',
                  icon: title.notInterested ? Icons.check_rounded : null,
                  filled: title.notInterested,
                  onPressed: () => _run(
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
            onChanged: (value) => _run(
              context,
              () => marks.setRating(title.id, title.type, value),
            ),
          ),
        ),
      ],
    );
  }
}
