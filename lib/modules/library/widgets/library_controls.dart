import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/components/filter_chip_button.dart';
import '../../../core/design_system/components/segmented_tabs.dart';
import '../../../core/design_system/foundations/app_space.dart';
import '../../../shared/titles/models/browse_query.dart';
import '../../../shared/titles/widgets/chip_row.dart';

const _statusLabels = <LibraryFilter, String>{
  LibraryFilter.all: 'All',
  LibraryFilter.watched: 'Watched',
  LibraryFilter.rated: 'Rated',
  LibraryFilter.notInterested: 'Not interested',
};

/// The pinned part of Library: type segments and the status chips.
/// Watchlist and favorites belong to My List and have no chip here.
class LibraryControls extends StatelessWidget {
  const LibraryControls({
    super.key,
    required this.type,
    required this.onType,
    required this.filter,
    required this.onFilter,
  });

  final String type;
  final ValueChanged<String> onType;
  final LibraryFilter filter;
  final ValueChanged<LibraryFilter> onFilter;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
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
            keyPrefix: 'library-type',
            options: const [
              SegmentOption('movie', 'Movies'),
              SegmentOption('tv', 'Shows'),
            ],
            selected: type,
            onChanged: onType,
          ),
        ),
        ChipRow(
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
      ],
    );
  }
}
