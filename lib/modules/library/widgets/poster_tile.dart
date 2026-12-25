import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/components/pressable.dart';
import '../../../core/design_system/foundations/app_colors.dart';
import '../../../core/design_system/foundations/app_space.dart';
import '../../../core/design_system/foundations/app_text.dart';
import '../../../shared/titles/models/title_format.dart';
import '../../../shared/titles/models/title_view.dart';
import '../../../shared/titles/widgets/poster_hero.dart';
import '../../../shared/titles/widgets/poster_image.dart';
import '../../../shared/titles/widgets/watched_badge.dart';

class PosterTile extends StatelessWidget {
  const PosterTile({
    super.key,
    required this.title,
    required this.cacheWidth,
    required this.onTap,
    required this.heroTag,
  });

  final TitleView title;
  final double cacheWidth;
  final VoidCallback onTap;
  final Object heroTag;

  @override
  Widget build(BuildContext context) {
    final status = title.rating != null
        ? 'rated ${title.rating} of 5'
        : title.watched
        ? 'watched'
        : title.notInterested
        ? 'not interested'
        : null;
    return Pressable(
      semanticLabel: titleSemantics(
        title.title,
        yearLabel(title.releaseDate, title.year),
        status: status,
      ),
      onTap: onTap,
      child: Stack(
        fit: StackFit.expand,
        children: [
          PosterHero(
            tag: heroTag,
            radius: AppRadius.poster,
            child: Opacity(
              opacity: title.notInterested ? 0.45 : 1,
              child: PosterImage(
                path: title.posterPath,
                title: title.title,
                cacheWidth: cacheWidth,
                radius: 0,
              ),
            ),
          ),
          Positioned(
            right: AppSpace.s4,
            bottom: AppSpace.s4,
            child: ExcludeSemantics(child: _Mark(title: title)),
          ),
        ],
      ),
    );
  }
}

class _Mark extends StatelessWidget {
  const _Mark({required this.title});

  final TitleView title;

  @override
  Widget build(BuildContext context) {
    if (title.rating != null) {
      return Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpace.s8,
          vertical: AppSpace.s4,
        ),
        decoration: BoxDecoration(
          color: AppColors.ink,
          borderRadius: BorderRadius.circular(AppRadius.pill),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.star_rounded, size: 12, color: AppColors.onDark),
            const SizedBox(width: 2),
            Text(
              '${title.rating}',
              style: AppText.caption.copyWith(color: AppColors.onDark),
            ),
          ],
        ),
      );
    }
    if (title.watched) return const WatchedBadge();
    return const SizedBox.shrink();
  }
}
