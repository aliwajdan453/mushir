import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/components/pressable.dart';
import '../../../core/design_system/foundations/app_colors.dart';
import '../../../core/design_system/foundations/app_space.dart';
import '../../../core/design_system/foundations/app_text.dart';
import '../../../core/router/app_navigator.dart';
import '../../../shared/titles/models/title_format.dart';
import '../../../shared/titles/models/title_view.dart';
import '../../../shared/titles/navigation/open_title.dart';
import '../../../shared/titles/widgets/poster_hero.dart';
import '../../../shared/titles/widgets/poster_image.dart';
import '../../../shared/titles/widgets/watched_badge.dart';
import '../providers/title_detail_providers.dart';

const _cardWidth = 112.0;
const _rail = 10;
const _enough = 6;

/// Catalog titles first; others fill the rail only when few catalog ones exist.
List<RelatedTitle> railItems(List<RelatedTitle>? related) {
  if (related == null) return const [];
  final inCatalog = related.where((r) => r.inCatalog).toList();
  if (inCatalog.length >= _enough) return inCatalog;
  final others = related.where((r) => !r.inCatalog);
  return [...inCatalog, ...others].take(_rail).toList();
}

class RelatedRail extends ConsumerWidget {
  const RelatedRail({super.key, required this.id, required this.type});

  final int id;
  final String type;

  double _height(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(1);
    return _cardWidth * 1.5 + AppSpace.s8 + 52 * scale;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = railItems(ref.watch(relatedTitlesProvider(id, type)).value);
    if (items.isEmpty) return const SliverToBoxAdapter(child: SizedBox());
    return SliverToBoxAdapter(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: AppSpace.s32),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: AppSpace.page),
            child: _RailHeading(),
          ),
          const SizedBox(height: AppSpace.s12),
          SizedBox(
            height: _height(context),
            child: ListView.separated(
              key: const ValueKey('related-rail'),
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.page),
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(width: AppSpace.s12),
              itemBuilder: (context, i) => RelatedCard(
                key: ValueKey('card-${items[i].type}-${items[i].id}'),
                item: items[i],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RailHeading extends StatelessWidget {
  const _RailHeading();

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: const Text('More like this', style: AppText.heading),
  );
}

class RelatedCard extends ConsumerWidget {
  const RelatedCard({super.key, required this.item});

  final RelatedTitle item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final year = yearLabel(null, item.year);
    final tag = 'related-${item.type}-${item.id}';
    final card = SizedBox(
      width: _cardWidth,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: _cardWidth * 1.5,
            child: Stack(
              fit: StackFit.expand,
              children: [
                item.inCatalog
                    ? PosterHero(
                        tag: tag,
                        radius: AppRadius.poster,
                        child: PosterImage(
                          path: item.posterPath,
                          title: item.title,
                          cacheWidth: _cardWidth,
                          radius: 0,
                        ),
                      )
                    : PosterImage(
                        path: null,
                        title: item.title,
                        cacheWidth: _cardWidth,
                        opacity: 0.7,
                      ),
                if (item.watched)
                  const Positioned(
                    right: AppSpace.s4,
                    bottom: AppSpace.s4,
                    child: WatchedBadge(),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpace.s8),
          Text(
            item.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppText.footnote.copyWith(color: AppColors.ink),
          ),
          if (year != null) Text(year, style: AppText.caption),
        ],
      ),
    );
    final label = titleSemantics(
      item.title,
      year,
      status: item.watched
          ? 'watched'
          : (item.inCatalog ? null : 'not in library'),
    );
    if (!item.inCatalog) {
      return Semantics(label: label, excludeSemantics: true, child: card);
    }
    return Pressable(
      key: ValueKey('related-${item.type}-${item.id}'),
      semanticLabel: label,
      inkRadius: const BorderRadius.all(Radius.circular(AppRadius.poster)),
      onTap: () => ref
          .read(appNavigatorProvider)
          .openTitle(id: item.id, type: item.type, heroTag: tag),
      child: card,
    );
  }
}
