import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/foundations/app_colors.dart';
import '../../../core/design_system/foundations/app_space.dart';
import '../models/title_view.dart';
import 'masonry_delegate.dart';
import 'poster_grid.dart';
import 'poster_tile.dart';

class TitleGrid extends StatelessWidget {
  const TitleGrid({
    super.key,
    required this.titles,
    required this.hasMore,
    required this.onOpen,
    required this.heroPrefix,
  });

  final List<TitleView> titles;
  final bool hasMore;
  final ValueChanged<TitleView> onOpen;
  final String heroPrefix;

  @override
  Widget build(BuildContext context) {
    final cell = posterDecodeWidth(MediaQuery.sizeOf(context).width);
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
            gridDelegate: const PosterMasonryDelegate(),
            itemCount: titles.length,
            itemBuilder: (context, index) {
              final title = titles[index];
              return PosterTile(
                key: ValueKey('tile-${title.type}-${title.id}'),
                title: title,
                cacheWidth: cell,
                heroTag: '$heroPrefix-${title.type}-${title.id}',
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
