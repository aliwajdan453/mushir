import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/components/app_sliver_page.dart';
import '../../../core/design_system/components/empty_state.dart';
import '../../../core/design_system/foundations/app_icons.dart';
import '../../../core/router/app_navigator.dart';
import '../../../shared/backup/widgets/backup_menu_button.dart';
import '../../../shared/titles/models/browse_query.dart';
import '../../../shared/titles/models/title_view.dart';
import '../../../shared/titles/navigation/open_title.dart';
import '../../../shared/titles/view_models/browse.dart';
import '../../../shared/titles/widgets/browse_pager.dart';
import '../../../shared/titles/widgets/poster_grid.dart';
import '../../../shared/titles/widgets/sliver_centered_state.dart';
import '../../../shared/titles/widgets/title_grid.dart';
import '../widgets/my_list_controls.dart';

class MyListPage extends ConsumerStatefulWidget {
  const MyListPage({super.key});

  @override
  ConsumerState<MyListPage> createState() => _MyListPageState();
}

class _MyListPageState extends ConsumerState<MyListPage>
    with BrowsePager<MyListPage> {
  String _type = 'movie';
  LibraryFilter _segment = LibraryFilter.watchlist;

  @override
  BrowseQuery get query => BrowseQuery(
    type: _type,
    filter: _segment,
    sort: BrowseSort.recentlyMarked,
  );

  void _setSegment(LibraryFilter value) => changeQuery(() => _segment = value);

  void _setType(String value) => changeQuery(() => _type = value);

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

  void _retry() => ref.invalidate(browseProvider(query));

  @override
  Widget build(BuildContext context) {
    final page = ref.watch(browseProvider(query));
    ref.listen(browseProvider(query), onPage);
    final shown = page.value;
    final watchlist = _segment == LibraryFilter.watchlist;

    return AppSliverPage(
      controller: scroll,
      title: 'My List',
      actions: const [BackupMenuButton(key: ValueKey('my-list-menu'))],
      pinned: MyListControls(
        segment: _segment,
        onSegment: _setSegment,
        type: _type,
        onType: _setType,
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
            child: EmptyState(
              icon: watchlist ? AppIcons.watchlist : AppIcons.favorite,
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
    );
  }
}
