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

/// "More like this". Titles outside the catalog are shown as non-tappable
/// cards only when too few in-catalog ones exist.
class RelatedRail extends ConsumerWidget {
  const RelatedRail({super.key, required this.id, required this.type});

  final int id;
  final String type;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final related = ref.watch(relatedTitlesProvider(id, type)).value;
    if (related == null || related.isEmpty) return const SizedBox.shrink();
    final inCatalog = related.where((r) => r.inCatalog).toList();
    final others = related.where((r) => !r.inCatalog).toList();
    final items = inCatalog.length >= _enough
        ? inCatalog
        : [...inCatalog, ...others].take(_rail).toList();
    if (items.isEmpty) return const SizedBox.shrink();
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final height = _cardWidth * 1.5 + AppSpace.s8 + 52 * scale;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: AppSpace.s32),
        Semantics(
          header: true,
          child: const Text('More like this', style: AppText.heading),
        ),
        const SizedBox(height: AppSpace.s12),
        SizedBox(
          height: height,
          child: ListView.separated(
            key: const ValueKey('related-rail'),
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(width: AppSpace.s12),
            itemBuilder: (context, i) => RelatedCard(item: items[i]),
          ),
        ),
      ],
    );
  }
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
                    : Opacity(
                        opacity: 0.7,
                        child: PosterImage(
                          path: null,
                          title: item.title,
                          cacheWidth: _cardWidth,
                        ),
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
      onTap: () => ref
          .read(appNavigatorProvider)
          .openTitle(id: item.id, type: item.type, heroTag: tag),
      child: card,
    );
  }
}
