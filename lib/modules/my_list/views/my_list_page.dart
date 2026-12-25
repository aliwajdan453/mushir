import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/components/empty_state.dart';
import '../../../core/design_system/components/filter_chip_button.dart';
import '../../../core/design_system/components/segmented_tabs.dart';
import '../../../core/design_system/foundations/app_space.dart';
import '../../../core/design_system/foundations/app_text.dart';
import '../../../core/router/app_navigator.dart';
import '../../../shared/titles/models/browse_query.dart';
import '../../../shared/titles/models/title_view.dart';
import '../../../shared/titles/navigation/open_title.dart';
import '../../../shared/titles/view_models/browse.dart';
import '../../../shared/titles/widgets/poster_grid.dart';
import '../../../shared/titles/widgets/title_grid.dart';

class MyListPage extends ConsumerStatefulWidget {
  const MyListPage({super.key});

  @override
  ConsumerState<MyListPage> createState() => _MyListPageState();
}

class _MyListPageState extends ConsumerState<MyListPage> {
  final _scroll = ScrollController();
  String _type = 'movie';
  LibraryFilter _segment = LibraryFilter.watchlist;
  bool _loadingMore = false;

  // Kept only for the query it belongs to, never across a segment or type switch.
  BrowsePage? _lastPage;
  BrowseQuery? _lastQuery;

  BrowseQuery get _query => BrowseQuery(
    type: _type,
    filter: _segment,
    sort: BrowseSort.recentlyMarked,
  );

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_maybeLoadMore);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _maybeLoadMore() {
    if (_loadingMore || !_scroll.hasClients) return;
    if (_lastQuery != _query || _lastPage?.hasMore != true) return;
    if (_scroll.position.extentAfter > 900) return;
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

  @override
  Widget build(BuildContext context) {
    final query = _query;
    final page = ref.watch(browseProvider(query));
    final fresh = page.value;
    if (fresh != null) {
      _lastPage = fresh;
      _lastQuery = query;
    }
    final shown = fresh ?? (_lastQuery == query ? _lastPage : null);
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeLoadMore());
    final watchlist = _segment == LibraryFilter.watchlist;

    return SafeArea(
      bottom: false,
      child: CustomScrollView(
        controller: _scroll,
        slivers: [
          const SliverPadding(
            padding: EdgeInsets.fromLTRB(
              AppSpace.page,
              AppSpace.s8,
              AppSpace.page,
              AppSpace.s12,
            ),
            sliver: SliverToBoxAdapter(
              child: Text('My List', style: AppText.largeTitle),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.page),
            sliver: SliverToBoxAdapter(
              child: SegmentedTabs<LibraryFilter>(
                keyPrefix: 'my-list',
                options: const [
                  SegmentOption(LibraryFilter.watchlist, 'Watchlist'),
                  SegmentOption(LibraryFilter.favorites, 'Favorites'),
                ],
                selected: _segment,
                onChanged: (value) => setState(() => _segment = value),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: SizedBox(
              height: AppSpace.minTarget + AppSpace.s12,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpace.page,
                  vertical: AppSpace.s8,
                ),
                children: [
                  FilterPill(
                    key: const ValueKey('my-list-movie'),
                    label: 'Movies',
                    selected: _type == 'movie',
                    onTap: () => setState(() => _type = 'movie'),
                  ),
                  const SizedBox(width: AppSpace.s8),
                  FilterPill(
                    key: const ValueKey('my-list-tv'),
                    label: 'Shows',
                    selected: _type == 'tv',
                    onTap: () => setState(() => _type = 'tv'),
                  ),
                ],
              ),
            ),
          ),
          if (shown == null && page.hasError)
            SliverFillRemaining(
              hasScrollBody: false,
              child: EmptyState(
                icon: Icons.error_outline_rounded,
                title: 'Could not load titles',
                message: 'Something went wrong on this phone.',
                actionLabel: 'Retry',
                onAction: () => ref.invalidate(browseProvider(query)),
              ),
            )
          else if (shown == null)
            const PosterGridSkeleton()
          else if (shown.titles.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: EmptyState(
                icon: watchlist
                    ? Icons.bookmark_border_rounded
                    : Icons.favorite_border_rounded,
                title: watchlist ? 'Nothing to watch yet' : 'No favorites yet',
                message: watchlist
                    ? 'Open a title and add it to your watchlist.'
                    : 'Open a title and mark it as a favorite.',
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
      ),
    );
  }
}
