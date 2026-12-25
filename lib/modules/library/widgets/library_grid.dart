import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/foundations/app_colors.dart';
import '../../../core/design_system/foundations/app_space.dart';
import '../../../shared/titles/models/title_view.dart';
import '../../../shared/titles/widgets/poster_grid.dart';
import 'poster_tile.dart';

class LibraryGrid extends StatelessWidget {
  const LibraryGrid({
    super.key,
    required this.titles,
    required this.hasMore,
    required this.onOpen,
  });

  final List<TitleView> titles;
  final bool hasMore;
  final ValueChanged<TitleView> onOpen;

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
      sliver: SliverMainAxisGroup(
        slivers: [
          SliverGrid.builder(
            gridDelegate: posterGridDelegate,
            itemCount: titles.length,
            itemBuilder: (context, index) {
              final title = titles[index];
              return PosterTile(
                key: ValueKey('tile-${title.type}-${title.id}'),
                title: title,
                cacheWidth: cell,
                heroTag: 'library-${title.type}-${title.id}',
                onTap: () => onOpen(title),
              );
            },
          ),
          if (hasMore)
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: AppSpace.s24),
                child: Center(
                  child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
