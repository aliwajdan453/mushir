import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/components/app_message.dart';
import '../../../core/design_system/components/app_spinner.dart';
import '../../../core/design_system/components/app_top_bar.dart';
import '../../../core/design_system/components/empty_state.dart';
import '../../../core/design_system/components/segmented_tabs.dart';
import '../../../core/design_system/foundations/app_icons.dart';
import '../../../core/design_system/foundations/app_motion.dart';
import '../../../core/router/app_navigator.dart';
import '../../../shared/titles/models/title_view.dart';
import '../../../shared/titles/navigation/open_title.dart';
import '../../../shared/titles/view_models/marks.dart';
import '../../../shared/titles/widgets/rating_sheet.dart';
import '../view_models/deck.dart';
import '../widgets/swipe_deck.dart';

enum _Mark { watched, notInterested, watchlist }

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

  Future<void> _mark(TitleView title, _Mark mark) async {
    final marks = ref.read(marksProvider.notifier);
    try {
      await switch (mark) {
        _Mark.watched => marks.setWatched(title.id, title.type, true),
        _Mark.notInterested => marks.setNotInterested(
          title.id,
          title.type,
          true,
        ),
        _Mark.watchlist => marks.setWatchlisted(title.id, title.type, true),
      };
    } catch (_) {
      if (mounted) showAppMessage(context, 'Could not save that. Try again.');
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
      if (mounted) showAppMessage(context, 'Could not save that. Try again.');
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

  void _setType(String value) => setState(() => _type = value);

  void _retry() => ref.invalidate(deckProvider(_type));

  @override
  Widget build(BuildContext context) {
    final deck = ref.watch(deckProvider(_type));
    final fresh = deck.value;
    if (fresh != null) _last[_type] = fresh;
    final titles = fresh ?? _last[_type];

    final inset = MediaQuery.paddingOf(context).bottom;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _TopBar(selected: _type, onChanged: _setType),
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(bottom: inset),
            child: titles == null
                ? deck.hasError
                      ? EmptyState(
                          icon: AppIcons.error,
                          title: 'Could not load titles',
                          message: 'Something went wrong on this phone.',
                          actionLabel: 'Retry',
                          onAction: _retry,
                        )
                      : const _DelayedSpinner()
                : titles.isEmpty
                ? EmptyState(
                    icon: AppIcons.empty,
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
                    onWatched: (t) => _mark(t, _Mark.watched),
                    onNotInterested: (t) => _mark(t, _Mark.notInterested),
                    onWatchlist: (t) => _mark(t, _Mark.watchlist),
                    onRate: _rate,
                    onOpen: _open,
                  ),
          ),
        ),
      ],
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.selected, required this.onChanged});

  final String selected;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final bar = AppTopBar(
      middle: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.3,
        child: SegmentedTabs<String>(
          keyPrefix: 'discover-type',
          options: const [
            SegmentOption('movie', 'Movies'),
            SegmentOption('tv', 'Shows'),
          ],
          selected: selected,
          onChanged: onChanged,
        ),
      ),
    );
    return SizedBox(
      height: bar.preferredSize.height + MediaQuery.paddingOf(context).top,
      child: bar,
    );
  }
}

/// Blank at first so a quick load never flashes a spinner.
class _DelayedSpinner extends StatefulWidget {
  const _DelayedSpinner();

  @override
  State<_DelayedSpinner> createState() => _DelayedSpinnerState();
}

class _DelayedSpinnerState extends State<_DelayedSpinner> {
  late final Timer _timer;
  bool _visible = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer(AppMotion.installReveal, _show);
  }

  void _show() {
    if (mounted) setState(() => _visible = true);
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _visible ? const Center(child: AppSpinner()) : const SizedBox.shrink();
}
