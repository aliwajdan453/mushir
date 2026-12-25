import 'package:material_ui/material_ui.dart';
import 'package:movies_app/data/title_view.dart';
import 'package:movies_app/ui/common/poster_grid.dart';
import 'package:movies_app/ui/onboarding/pick_selection.dart';
import 'package:movies_app/ui/onboarding/pick_tile.dart';
import 'package:movies_app/ui/theme.dart';

/// Sliver grid of selectable posters; rebuilds on selection changes.
class PickGrid extends StatelessWidget {
  const PickGrid({super.key, required this.titles, required this.selection});

  final List<TitleView> titles;
  final PickSelection selection;

  @override
  Widget build(BuildContext context) {
    final cell = posterCellWidth(MediaQuery.sizeOf(context).width);
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.page,
        AppSpace.s8,
        AppSpace.page,
        AppSpace.s24,
      ),
      sliver: ListenableBuilder(
        listenable: selection,
        builder: (context, _) => SliverGrid.builder(
          gridDelegate: posterGridDelegate,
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
  }
}
