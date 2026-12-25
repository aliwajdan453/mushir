import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/components/app_snack.dart';
import '../../../core/design_system/components/empty_state.dart';
import '../../../core/design_system/components/segmented_tabs.dart';
import '../../../core/design_system/foundations/app_space.dart';
import '../../../core/router/app_navigator.dart';
import '../../../shared/titles/models/title_view.dart';
import '../../../shared/titles/navigation/open_title.dart';
import '../../../shared/titles/view_models/marks.dart';
import '../../../shared/titles/widgets/rating_sheet.dart';
import '../view_models/deck.dart';
import '../widgets/swipe_deck.dart';

class DiscoverPage extends ConsumerStatefulWidget {
  const DiscoverPage({super.key, this.onOpenLibrary});

  final VoidCallback? onOpenLibrary;

  @override
  ConsumerState<DiscoverPage> createState() => _DiscoverPageState();
}

class _DiscoverPageState extends ConsumerState<DiscoverPage> {
  String _type = 'movie';

  // Cards stay visible while the deck refills after a mark.
  final Map<String, List<TitleView>> _last = {};

  Future<void> _mark(TitleView title, {required bool watched}) async {
    final marks = ref.read(marksProvider.notifier);
    try {
      if (watched) {
        await marks.setWatched(title.id, title.type, true);
      } else {
        await marks.setNotInterested(title.id, title.type, true);
      }
    } catch (_) {
      if (mounted) showAppSnack(context, 'Could not save that. Try again.');
      rethrow;
    }
  }

  Future<void> _rate(TitleView title) async {
    final picked = await showRatingSheet(
      context,
      title: title.title,
      rating: title.rating,
      review: title.review,
    );
    if (picked == null || !mounted) return;
    try {
      await ref
          .read(marksProvider.notifier)
          .rateAndReview(
            title.id,
            title.type,
            rating: picked.rating,
            review: picked.review,
          );
    } catch (_) {
      if (mounted) showAppSnack(context, 'Could not save that. Try again.');
    }
  }

  void _open(TitleView title) {
    ref
        .read(appNavigatorProvider)
        .openTitle(
          id: title.id,
          type: title.type,
          seed: title,
          heroTag: 'discover-${title.type}-${title.id}',
        );
  }

  @override
  Widget build(BuildContext context) {
    final deck = ref.watch(deckProvider(_type));
    final fresh = deck.value;
    if (fresh != null) _last[_type] = fresh;
    final titles = fresh ?? _last[_type];

    return SafeArea(
      bottom: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpace.page,
              AppSpace.s8,
              AppSpace.page,
              AppSpace.s4,
            ),
            child: SegmentedTabs<String>(
              keyPrefix: 'discover-type',
              options: const [
                SegmentOption('movie', 'Movies'),
                SegmentOption('tv', 'Shows'),
              ],
              selected: _type,
              onChanged: (value) => setState(() => _type = value),
            ),
          ),
          Expanded(
            child: titles == null
                ? deck.hasError
                      ? EmptyState(
                          icon: Icons.error_outline_rounded,
                          title: 'Could not load titles',
                          message: 'Something went wrong on this phone.',
                          actionLabel: 'Retry',
                          onAction: () => ref.invalidate(deckProvider(_type)),
                        )
                      : const SizedBox.shrink()
                : titles.isEmpty
                ? EmptyState(
                    icon: Icons.done_all_rounded,
                    title: 'You have seen everything here',
                    message:
                        'There are no more suggestions in this deck for now.',
                    actionLabel: widget.onOpenLibrary == null
                        ? null
                        : 'Open library',
                    onAction: widget.onOpenLibrary,
                  )
                : SwipeDeck(
                    titles: titles,
                    onWatched: (t) => _mark(t, watched: true),
                    onNotInterested: (t) => _mark(t, watched: false),
                    onRate: _rate,
                    onOpen: _open,
                  ),
          ),
        ],
      ),
    );
  }
}
