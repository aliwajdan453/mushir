import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/components/app_sliver_page.dart';
import '../../../core/design_system/components/empty_state.dart';
import '../../../core/design_system/foundations/app_icons.dart';
import '../../../core/router/app_navigator.dart';
import '../../../shared/titles/models/browse_query.dart';
import '../../../shared/titles/models/title_view.dart';
import '../../../shared/titles/navigation/open_title.dart';
import '../../../shared/titles/view_models/browse.dart';
import '../../../shared/titles/widgets/above_tab_bar.dart';
import '../../../shared/titles/widgets/poster_grid.dart';
import '../../../shared/titles/widgets/title_grid.dart';
import '../widgets/my_list_controls.dart';

class MyListPage extends ConsumerStatefulWidget {
  const MyListPage({super.key});

  @override
  ConsumerState<MyListPage> createState() => _MyListPageState();
}

class _MyListPageState extends ConsumerState<MyListPage> {
  // Owned by the shell, so the tab bar and status bar can scroll it.
  ScrollController? _scroll;
  String _type = 'movie';
  LibraryFilter _segment = LibraryFilter.watchlist;
  bool _loadingMore = false;
  bool _checkQueued = false;

  // Kept only for the query it belongs to, never across a segment or type switch.
  BrowsePage? _lastPage;
  BrowseQuery? _lastQuery;

  BrowseQuery get _query => BrowseQuery(
    type: _type,
    filter: _segment,
    sort: BrowseSort.recentlyMarked,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final next = PrimaryScrollController.of(context);
    if (next == _scroll) return;
    _scroll?.removeListener(_maybeLoadMore);
    _scroll = next..addListener(_maybeLoadMore);
  }

  @override
  void dispose() {
    _scroll?.removeListener(_maybeLoadMore);
    super.dispose();
  }

  void _changeQuery(VoidCallback change) {
    setState(change);
    _showTop();
    _scheduleLoadCheck();
  }

  // The controls are pinned, so new results may arrive while scrolled down.
  void _showTop() {
    final scroll = _scroll;
    if (scroll != null && scroll.hasClients && scroll.offset > 0) {
      scroll.jumpTo(0);
    }
  }

  // A page shorter than the viewport never scrolls, so check after layout.
  void _scheduleLoadCheck() {
    if (_checkQueued) return;
    _checkQueued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkQueued = false;
      if (mounted) _maybeLoadMore();
    });
  }

  void _onPage(AsyncValue<BrowsePage>? previous, AsyncValue<BrowsePage> next) {
    if (next.hasValue) _scheduleLoadCheck();
  }

  void _setSegment(LibraryFilter value) => _changeQuery(() => _segment = value);

  void _setType(String value) => _changeQuery(() => _type = value);

  void _maybeLoadMore() {
    final scroll = _scroll;
    if (_loadingMore || scroll == null || !scroll.hasClients) return;
    if (_lastQuery != _query || _lastPage?.hasMore != true) return;
    if (scroll.position.extentAfter > 900) return;
    _loadingMore = true;
    ref
        .read(browseProvider(_query).notifier)
        .loadMore()
        // The rows stay on screen; the next scroll tries again.
        .catchError((Object _) {})
        .whenComplete(() => _loadingMore = false);
  }

  void _open(TitleView title) {
    ref
        .read(appNavigatorProvider)
        .openTitle(
          id: title.id,
          type: title.type,
          seed: title,
          heroTag: 'mylist-${title.type}-${title.id}',
        );
  }

  void _retry() => ref.invalidate(browseProvider(_query));

  @override
  Widget build(BuildContext context) {
    final query = _query;
    final page = ref.watch(browseProvider(query));
    ref.listen(browseProvider(query), _onPage);
    final fresh = page.value;
    if (fresh != null) {
      _lastPage = fresh;
      _lastQuery = query;
    }
    final shown = fresh ?? (_lastQuery == query ? _lastPage : null);
    final watchlist = _segment == LibraryFilter.watchlist;

    return AppSliverPage(
      controller: _scroll,
      title: 'My List',
      pinned: MyListControls(
        segment: _segment,
        onSegment: _setSegment,
        type: _type,
        onType: _setType,
      ),
      slivers: [
        if (shown == null && page.hasError)
          SliverFillRemaining(
            hasScrollBody: false,
            child: AboveTabBar(
              child: EmptyState(
                icon: AppIcons.error,
                title: 'Could not load titles',
                message: 'Something went wrong on this phone.',
                actionLabel: 'Retry',
                onAction: _retry,
              ),
            ),
          )
        else if (shown == null)
          const PosterGridSkeleton()
        else if (shown.titles.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: AboveTabBar(
              child: EmptyState(
                icon: watchlist ? AppIcons.watchlist : AppIcons.favorite,
                title: watchlist ? 'Nothing to watch yet' : 'No favorites yet',
                message: watchlist
                    ? 'Open a title and add it to your watchlist.'
                    : 'Open a title and mark it as a favorite.',
              ),
            ),
          )
        else
          TitleGrid(
            heroPrefix: 'mylist',
            titles: shown.titles,
            hasMore: shown.hasMore,
            onOpen: _open,
          ),
      ],
    );
  }
}
