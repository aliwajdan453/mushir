import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/components/empty_state.dart';
import '../../../core/design_system/components/segmented_tabs.dart';
import '../../../core/design_system/foundations/app_motion.dart';
import '../../../core/design_system/foundations/app_space.dart';
import '../../../core/router/app_navigator.dart';
import '../../../core/router/overlay_navigation.dart';
import '../../../core/utils/debouncer.dart';
import '../../../shared/onboarding/view_models/onboarding.dart';
import '../../../shared/titles/models/browse_query.dart';
import '../../../shared/titles/models/title_view.dart';
import '../../../shared/titles/navigation/open_title.dart';
import '../../../shared/titles/view_models/browse.dart';
import '../../../shared/titles/widgets/poster_grid.dart';
import '../../../shared/titles/widgets/title_grid.dart';
import '../widgets/library_controls.dart';
import '../widgets/library_empty.dart';
import '../widgets/library_header.dart';

class LibraryPage extends ConsumerStatefulWidget {
  const LibraryPage({super.key});

  @override
  ConsumerState<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends ConsumerState<LibraryPage> {
  final _scroll = ScrollController();
  final _search = TextEditingController();
  final _debounce = Debouncer(AppMotion.searchDebounce);
  String _type = 'movie';
  String _text = '';
  LibraryFilter _filter = LibraryFilter.all;
  BrowseSort _sort = BrowseSort.popular;
  int? _genreId;
  bool _loadingMore = false;

  // Previous results stay on screen while a new query loads.
  BrowsePage? _lastPage;

  BrowseQuery get _query => BrowseQuery(
    type: _type,
    filter: _filter,
    genreId: _genreId,
    sort: _sort,
    query: _text,
  );

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_maybeLoadMore);
  }

  @override
  void dispose() {
    _debounce.cancel();
    _scroll.dispose();
    _search.dispose();
    super.dispose();
  }

  void _selectType(String value) {
    setState(() {
      _type = value;
      _genreId = null;
    });
  }

  void _onQuery(String text) {
    _debounce.run(() {
      if (mounted) setState(() => _text = text.trim());
    });
  }

  void _maybeLoadMore() {
    if (_loadingMore || !_scroll.hasClients) return;
    if (_lastPage?.hasMore != true) return;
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
          heroTag: 'library-${title.type}-${title.id}',
        );
  }

  Future<void> _onMenu(LibraryMenuAction action) async {
    final redo = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Redo onboarding?'),
        content: const Text('You will pick titles you like again.'),
        actions: [
          TextButton(
            onPressed: () => context.dismissOverlay(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            key: const ValueKey('redo-confirm'),
            onPressed: () => context.dismissOverlay(true),
            child: const Text('Redo'),
          ),
        ],
      ),
    );
    if (redo == true) await ref.read(onboardingProvider.notifier).reset();
  }

  void _clearFilters() {
    _search.clear();
    setState(() {
      _text = '';
      _genreId = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final page = ref.watch(browseProvider(_query));
    final fresh = page.value;
    if (fresh != null) _lastPage = fresh;
    final shown = fresh ?? _lastPage;
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeLoadMore());

    return SafeArea(
      bottom: false,
      child: CustomScrollView(
        controller: _scroll,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(
              AppSpace.page,
              AppSpace.s8,
              AppSpace.s8,
              AppSpace.s12,
            ),
            sliver: SliverToBoxAdapter(child: LibraryHeader(onMenu: _onMenu)),
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.page),
            sliver: SliverToBoxAdapter(
              child: SegmentedTabs<String>(
                keyPrefix: 'library-type',
                options: const [
                  SegmentOption('movie', 'Movies'),
                  SegmentOption('tv', 'Shows'),
                ],
                selected: _type,
                onChanged: _selectType,
              ),
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: AppSpace.s12)),
          SliverToBoxAdapter(
            child: LibraryControls(
              type: _type,
              search: _search,
              onQuery: _onQuery,
              filter: _filter,
              onFilter: (value) => setState(() => _filter = value),
              genreId: _genreId,
              onGenre: (id) => setState(() => _genreId = id),
              sort: _sort,
              onSort: (value) => setState(() => _sort = value),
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
                onAction: () => ref.invalidate(browseProvider(_query)),
              ),
            )
          else if (shown == null)
            const PosterGridSkeleton()
          else if (shown.titles.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: LibraryEmpty(
                filter: _filter,
                query: _text,
                hasGenre: _genreId != null,
                onClear: _clearFilters,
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
      ),
    );
  }
}
