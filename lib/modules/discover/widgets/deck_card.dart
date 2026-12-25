import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/foundations/app_colors.dart';
import '../../../core/design_system/foundations/app_space.dart';
import '../../../core/design_system/foundations/app_text.dart';
import '../../../shared/titles/models/title_format.dart';
import '../../../shared/titles/models/title_view.dart';
import '../../../shared/titles/widgets/poster_hero.dart';
import '../../../shared/titles/widgets/poster_image.dart';

/// One card of the swipe deck; built once per title and width.
class DeckCard extends StatelessWidget {
  DeckCard({super.key, required this.title, required this.width, this.heroTag})
    : meta = _metaOf(title);

  final TitleView title;
  final double width;
  final Object? heroTag;
  final String meta;

  static String _metaOf(TitleView title) => [
    ?yearLabel(title.releaseDate, title.year),
    if (title.voteAverage != null && title.voteAverage! > 0)
      title.voteAverage!.toStringAsFixed(1),
  ].join('  ·  ');

  @override
  Widget build(BuildContext context) {
    Widget poster = PosterImage(
      path: title.posterPath,
      title: title.title,
      size: PosterSize.w500,
      cacheWidth: width,
      radius: 0,
    );
    if (heroTag != null) {
      poster = PosterHero(
        tag: heroTag!,
        radius: AppRadius.deck,
        keepInPlace: true,
        child: poster,
      );
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.deck),
        boxShadow: const [
          BoxShadow(
            color: AppColors.deckCardShadow,
            blurRadius: 24,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.deck),
        child: Stack(
          fit: StackFit.expand,
          children: [
            poster,
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    AppColors.deckCaptionScrimStart,
                    AppColors.deckCaptionScrimEnd,
                  ],
                  stops: [0.6, 1],
                ),
              ),
            ),
            Positioned(
              left: AppSpace.s20,
              right: AppSpace.s20,
              bottom: AppSpace.s20,
              child: MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.3,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.title.copyWith(color: AppColors.onDark),
                    ),
                    if (meta.isNotEmpty) ...[
                      const SizedBox(height: AppSpace.s4),
                      Text(
                        meta,
                        style: AppText.callout.copyWith(
                          color: AppColors.onDark,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Fades with [opacity]; mounted at all times so showing it costs no build.
class DeckStamp extends StatelessWidget {
  const DeckStamp({super.key, required this.label, required this.opacity});

  final String label;
  final Animation<double> opacity;

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: opacity,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.poster),
          border: Border.all(color: AppColors.onDark, width: 2),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpace.s12,
            vertical: AppSpace.s4,
          ),
          child: Text(label, style: AppText.stamp),
        ),
      ),
    );
  }
}
