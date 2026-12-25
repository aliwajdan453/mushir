import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/components/app_dialog.dart';
import '../../../core/design_system/components/app_menu_button.dart';
import '../../../core/design_system/components/app_sliver_page.dart';
import '../../../core/design_system/components/empty_state.dart';
import '../../../core/design_system/components/search_field.dart';
import '../../../core/design_system/foundations/app_icons.dart';
import '../../../core/design_system/foundations/app_motion.dart';
import '../../../core/router/app_navigator.dart';
import '../../../core/utils/debouncer.dart';
import '../../../shared/onboarding/view_models/onboarding.dart';
import '../../../shared/titles/models/browse_query.dart';
import '../../../shared/titles/models/title_view.dart';
import '../../../shared/titles/navigation/open_title.dart';
import '../../../shared/titles/view_models/browse.dart';
import '../../../shared/titles/widgets/above_tab_bar.dart';
import '../../../shared/titles/widgets/poster_grid.dart';
import '../../../shared/titles/widgets/title_grid.dart';
import '../widgets/library_controls.dart';
import '../widgets/library_empty.dart';
import '../widgets/library_filter_sheet.dart';

enum _LibraryMenu { redoOnboarding }

class LibraryPage extends ConsumerStatefulWidget {
  const LibraryPage({super.key});

  @override
  ConsumerState<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends ConsumerState<LibraryPage> {
  final _search = TextEditingController();
  final _debounce = Debouncer(AppMotion.searchDebounce);
  // Owned by the shell, so the tab bar and status bar can scroll it.
  ScrollController? _scroll;
  String _type = 'movie';
  String _text = '';
  LibraryFilter _filter = LibraryFilter.all;
  BrowseSort _sort = BrowseSort.popular;
  int? _genreId;
  bool _loadingMore = false;
  bool _checkQueued = false;

  // Previous results stay on screen while a new query loads.
  BrowsePage? _lastPage;

  BrowseQuery get _query => BrowseQuery(
    type: _type,
    filter: _filter,
    genreId: _genreId,
    sort: _sort,
    query: _text,
  );

  bool get _filterActive => _genreId != null || _sort != BrowseSort.popular;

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
    _debounce.cancel();
    _scroll?.removeListener(_maybeLoadMore);
    _search.dispose();
    super.dispose();
  }

  void _changeQuery(VoidCallback change) {
    setState(change);
    _showTop();
    _scheduleLoadCheck();
  }

  // The filters are pinned, so new results may arrive while scrolled down.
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

  void _selectType(String value) => _changeQuery(() {
    _type = value;
    _genreId = null;
  });

  void _setFilter(LibraryFilter value) => _changeQuery(() => _filter = value);

  void _setGenre(int? id) => _changeQuery(() => _genreId = id);

  void _setSort(BrowseSort value) => _changeQuery(() => _sort = value);

  void _onQuery(String text) {
    _debounce.run(() {
      if (mounted) _changeQuery(() => _text = text.trim());
    });
  }

  void _maybeLoadMore() {
    final scroll = _scroll;
    if (_loadingMore || scroll == null || !scroll.hasClients) return;
    if (_lastPage?.hasMore != true) return;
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
          heroTag: 'library-${title.type}-${title.id}',
        );
  }

  Future<void> _onMenu(_LibraryMenu action) async {
    final redo = await showAppConfirm(
      context,
      title: 'Redo onboarding?',
      message: 'You will pick titles you like again.',
      confirmLabel: 'Redo',
      confirmKey: const ValueKey('redo-confirm'),
    );
    if (redo) await ref.read(onboardingProvider.notifier).reset();
  }

  void _openFilter() {
    showLibraryFilterSheet(
      context,
      type: _type,
      genreId: _genreId,
      sort: _sort,
      onGenre: _setGenre,
      onSort: _setSort,
    );
  }

  void _clearFilters() {
    _search.clear();
    _changeQuery(() {
      _text = '';
      _genreId = null;
    });
  }

  void _retry() => ref.invalidate(browseProvider(_query));

  @override
  Widget build(BuildContext context) {
    final page = ref.watch(browseProvider(_query));
    ref.listen(browseProvider(_query), _onPage);
    final fresh = page.value;
    if (fresh != null) _lastPage = fresh;
    final shown = fresh ?? _lastPage;

    return AppSliverPage(
      controller: _scroll,
      title: 'Library',
      actions: [
        LibraryFilterButton(
          key: const ValueKey('library-filter'),
          active: _filterActive,
          onTap: _openFilter,
        ),
        AppMenuButton<_LibraryMenu>(
          key: const ValueKey('library-menu'),
          icon: AppIcons.more,
          tooltip: 'More',
          items: const [
            AppMenuItem(
              value: _LibraryMenu.redoOnboarding,
              label: 'Redo onboarding',
            ),
          ],
          onSelected: _onMenu,
        ),
      ],
      search: SearchField(
        key: const ValueKey('library-search'),
        controller: _search,
        onChanged: _onQuery,
        hint: _type == 'tv' ? 'Search shows' : 'Search movies',
      ),
      pinned: LibraryControls(
        type: _type,
        onType: _selectType,
        filter: _filter,
        onFilter: _setFilter,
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
              child: LibraryEmpty(
                filter: _filter,
                query: _text,
                hasGenre: _genreId != null,
                onClear: _clearFilters,
              ),
            ),
          )
        else
          TitleGrid(
            heroPrefix: 'library',
            titles: shown.titles,
            hasMore: shown.hasMore,
            onOpen: _open,
          ),
      ],
    );
  }
}
