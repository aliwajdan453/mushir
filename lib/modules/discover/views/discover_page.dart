import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/components/app_message.dart';
import '../../../core/design_system/components/app_spinner.dart';
import '../../../core/design_system/components/app_top_bar.dart';
import '../../../core/design_system/components/delayed_reveal.dart';
import '../../../core/design_system/components/empty_state.dart';
import '../../../core/design_system/components/segmented_tabs.dart';
import '../../../core/design_system/foundations/app_icons.dart';
import '../../../core/design_system/foundations/app_motion.dart';
import '../../../core/router/app_navigator.dart';
import '../../../shared/titles/models/title_view.dart';
import '../../../shared/titles/navigation/open_title.dart';
import '../../../shared/titles/view_models/marks.dart';
import '../../../shared/titles/widgets/mark_actions.dart';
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
            child: _DeckArea(
              titles: titles,
              hasError: deck.hasError,
              onRetry: _retry,
              onOpenLibrary: widget.onOpenLibrary,
              onWatched: (t) => _mark(t, _Mark.watched),
              onNotInterested: (t) => _mark(t, _Mark.notInterested),
              onWatchlist: (t) => _mark(t, _Mark.watchlist),
              onRate: (t) => rateTitle(context, ref, t),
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

class _DeckArea extends StatelessWidget {
  const _DeckArea({
    required this.titles,
    required this.hasError,
    required this.onRetry,
    required this.onOpenLibrary,
    required this.onWatched,
    required this.onNotInterested,
    required this.onWatchlist,
    required this.onRate,
    required this.onOpen,
  });

  final List<TitleView>? titles;
  final bool hasError;
  final VoidCallback onRetry;
  final VoidCallback? onOpenLibrary;
  final TitleAction onWatched;
  final TitleAction onNotInterested;
  final TitleAction onWatchlist;
  final ValueChanged<TitleView> onRate;
  final ValueChanged<TitleView> onOpen;

  @override
  Widget build(BuildContext context) {
    final shown = titles;
    if (shown == null) {
      if (hasError) {
        return EmptyState(
          icon: AppIcons.error,
          title: 'Could not load titles',
          message: 'Something went wrong on this phone.',
          actionLabel: 'Retry',
          onAction: onRetry,
        );
      }
      return const DelayedReveal(
        delay: AppMotion.installReveal,
        child: Center(child: AppSpinner()),
      );
    }
    if (shown.isEmpty) {
      return EmptyState(
        icon: AppIcons.empty,
        title: 'You have seen everything here',
        message: 'There are no more suggestions in this deck for now.',
        actionLabel: onOpenLibrary == null ? null : 'Open library',
        onAction: onOpenLibrary,
      );
    }
    return SwipeDeck(
      titles: shown,
      onWatched: onWatched,
      onNotInterested: onNotInterested,
      onWatchlist: onWatchlist,
      onRate: onRate,
      onOpen: onOpen,
    );
  }
}
