import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/components/filter_chip_button.dart';
import '../../../core/design_system/components/segmented_tabs.dart';
import '../../../core/design_system/foundations/app_space.dart';
import '../../../shared/titles/models/browse_query.dart';
import '../../../shared/titles/widgets/chip_row.dart';

/// The pinned part of My List: watchlist or favorites, then movies or shows.
class MyListControls extends StatelessWidget {
  const MyListControls({
    super.key,
    required this.segment,
    required this.onSegment,
    required this.type,
    required this.onType,
  });

  final LibraryFilter segment;
  final ValueChanged<LibraryFilter> onSegment;
  final String type;
  final ValueChanged<String> onType;

  void _movies() => onType('movie');

  void _shows() => onType('tv');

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
          child: SegmentedTabs<LibraryFilter>(
            keyPrefix: 'my-list',
            options: const [
              SegmentOption(LibraryFilter.watchlist, 'Watchlist'),
              SegmentOption(LibraryFilter.favorites, 'Favorites'),
            ],
            selected: segment,
            onChanged: onSegment,
          ),
        ),
        ChipRow(
          children: [
            FilterPill(
              key: const ValueKey('my-list-movie'),
              label: 'Movies',
              selected: type == 'movie',
              onTap: _movies,
            ),
            FilterPill(
              key: const ValueKey('my-list-tv'),
              label: 'Shows',
              selected: type == 'tv',
              onTap: _shows,
            ),
          ],
        ),
      ],
    );
  }
}
