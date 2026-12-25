import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/components/filter_chip_button.dart';
import '../../../core/design_system/components/search_field.dart';
import '../../../core/design_system/foundations/app_space.dart';
import '../../../shared/titles/models/browse_query.dart';
import '../../../shared/titles/models/genre_labels.dart';

const _statusLabels = <LibraryFilter, String>{
  LibraryFilter.all: 'All',
  LibraryFilter.watched: 'Watched',
  LibraryFilter.rated: 'Rated',
  LibraryFilter.notInterested: 'Not interested',
};

const _sortLabels = <BrowseSort, String>{
  BrowseSort.popular: 'Popular',
  BrowseSort.topRated: 'Top rated',
  BrowseSort.newest: 'Newest',
};

/// Search + sort, status chips and genre chips.
class LibraryControls extends StatelessWidget {
  const LibraryControls({
    super.key,
    required this.type,
    required this.search,
    required this.onQuery,
    required this.filter,
    required this.onFilter,
    required this.genreId,
    required this.onGenre,
    required this.sort,
    required this.onSort,
  });

  final String type;
  final TextEditingController search;
  final ValueChanged<String> onQuery;
  final LibraryFilter filter;
  final ValueChanged<LibraryFilter> onFilter;
  final int? genreId;
  final ValueChanged<int?> onGenre;
  final BrowseSort sort;
  final ValueChanged<BrowseSort> onSort;

  @override
  Widget build(BuildContext context) {
    final genres = type == 'tv' ? tvGenreIds : movieGenreIds;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.page),
          child: Row(
            children: [
              Expanded(
                child: SearchField(
                  key: const ValueKey('library-search'),
                  controller: search,
                  onChanged: onQuery,
                  hint: type == 'tv' ? 'Search shows' : 'Search movies',
                ),
              ),
              const SizedBox(width: AppSpace.s4),
              PopupMenuButton<BrowseSort>(
                key: const ValueKey('library-sort'),
                tooltip: 'Sort: ${_sortLabels[sort]}',
                icon: const Icon(Icons.swap_vert_rounded),
                initialValue: sort,
                onSelected: onSort,
                itemBuilder: (_) => [
                  for (final entry in _sortLabels.entries)
                    CheckedPopupMenuItem(
                      value: entry.key,
                      checked: entry.key == sort,
                      child: Text(entry.value),
                    ),
                ],
              ),
            ],
          ),
        ),
        _ChipRow(
          children: [
            for (final entry in _statusLabels.entries)
              FilterPill(
                key: ValueKey('filter-${entry.key.name}'),
                label: entry.value,
                selected: filter == entry.key,
                onTap: () => onFilter(entry.key),
              ),
          ],
        ),
        _ChipRow(
          children: [
            FilterPill(
              key: const ValueKey('genre-all'),
              label: 'All genres',
              selected: genreId == null,
              onTap: () => onGenre(null),
            ),
            for (final id in genres)
              FilterPill(
                key: ValueKey('genre-$id'),
                label: genreLabel(id),
                selected: genreId == id,
                onTap: () => onGenre(genreId == id ? null : id),
              ),
          ],
        ),
      ],
    );
  }
}

class _ChipRow extends StatelessWidget {
  const _ChipRow({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: AppSpace.minTarget + AppSpace.s4,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.page),
        itemCount: children.length,
        separatorBuilder: (_, _) => const SizedBox(width: AppSpace.s8),
        itemBuilder: (_, i) => children[i],
      ),
    );
  }
}
