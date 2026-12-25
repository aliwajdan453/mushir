import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/components/app_dialog.dart';
import '../../../core/design_system/components/app_menu_button.dart';
import '../../../core/design_system/components/app_message.dart';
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
import '../../../shared/titles/widgets/browse_pager.dart';
import '../../../shared/titles/widgets/poster_grid.dart';
import '../../../shared/titles/widgets/sliver_centered_state.dart';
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

class _LibraryPageState extends ConsumerState<LibraryPage>
    with BrowsePager<LibraryPage> {
  final _search = TextEditingController();
  final _debounce = Debouncer(AppMotion.searchDebounce);
  String _type = 'movie';
  String _text = '';
  LibraryFilter _filter = LibraryFilter.all;
  BrowseSort _sort = BrowseSort.popular;
  int? _genreId;

  // Previous results stay on screen while a new query loads.
  BrowsePage? _lastPage;

  @override
  BrowseQuery get query => BrowseQuery(
    type: _type,
    filter: _filter,
    genreId: _genreId,
    sort: _sort,
    query: _text,
  );

  bool get _filterActive => _genreId != null || _sort != BrowseSort.popular;

  @override
  void dispose() {
    _debounce.cancel();
    _search.dispose();
    super.dispose();
  }

  void _selectType(String value) => changeQuery(() {
    _type = value;
    _genreId = null;
  });

  void _setFilter(LibraryFilter value) => changeQuery(() => _filter = value);

  void _setGenre(int? id) => changeQuery(() => _genreId = id);

  void _setSort(BrowseSort value) => changeQuery(() => _sort = value);

  void _onQuery(String text) {
    _debounce.run(() {
      if (mounted) changeQuery(() => _text = text.trim());
    });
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
    if (!redo || !mounted) return;
    unawaited(HapticFeedback.mediumImpact());
    try {
      await ref.read(onboardingProvider.notifier).reset();
    } catch (_) {
      if (mounted) showAppMessage(context, 'Could not save that. Try again.');
    }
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
    changeQuery(() {
      _text = '';
      _genreId = null;
    });
  }

  void _retry() => ref.invalidate(browseProvider(query));

  @override
  Widget build(BuildContext context) {
    final page = ref.watch(browseProvider(query));
    ref.listen(browseProvider(query), onPage);
    final fresh = page.value;
    if (fresh != null) _lastPage = fresh;
    final shown = fresh ?? _lastPage;

    return AppSliverPage(
      controller: scroll,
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
          SliverCenteredState(
            child: EmptyState(
              icon: AppIcons.error,
              title: 'Could not load titles',
              message: 'Something went wrong on this phone.',
              actionLabel: 'Retry',
              onAction: _retry,
            ),
          )
        else if (shown == null)
          const PosterGridSkeleton()
        else if (shown.titles.isEmpty)
          SliverCenteredState(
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
    );
  }
}
