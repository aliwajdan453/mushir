import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/foundations/app_space.dart';
import '../../../core/design_system/foundations/app_text.dart';
import '../../../shared/titles/models/title_view.dart';
import '../../../shared/titles/widgets/masonry_delegate.dart';
import '../../../shared/titles/widgets/poster_grid.dart';
import '../models/pick_selection.dart';
import 'pick_tile.dart';

class PickGrid extends StatelessWidget {
  const PickGrid({
    super.key,
    required this.titles,
    required this.selection,
    this.heading,
  });

  final List<TitleView> titles;
  final PickSelection selection;
  final String? heading;

  @override
  Widget build(BuildContext context) {
    final cell = posterDecodeWidth(MediaQuery.sizeOf(context).width);
    final grid = SliverPadding(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.page,
        AppSpace.s8,
        AppSpace.page,
        AppSpace.s24,
      ),
      sliver: ListenableBuilder(
        listenable: selection,
        builder: (context, _) => SliverGrid.builder(
          gridDelegate: const PosterMasonryDelegate(),
          itemCount: titles.length,
          itemBuilder: (context, index) {
            final title = titles[index];
            return PickTile(
              key: ValueKey('pick-${title.type}-${title.id}'),
              title: title,
              cacheWidth: cell,
              selected: selection.contains(keyOf(title)),
              onToggle: () => selection.toggle(title),
            );
          },
        ),
      ),
    );
    final text = heading;
    if (text == null) return grid;
    return SliverMainAxisGroup(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.page,
            AppSpace.s8,
            AppSpace.page,
            0,
          ),
          sliver: SliverToBoxAdapter(
            child: Semantics(
              header: true,
              child: Text(text, style: AppText.heading),
            ),
          ),
        ),
        grid,
      ],
    );
  }
}
