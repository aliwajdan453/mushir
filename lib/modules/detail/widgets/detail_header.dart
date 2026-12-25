import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/foundations/app_colors.dart';
import '../../../core/design_system/foundations/app_space.dart';
import '../../../core/design_system/foundations/app_text.dart';
import '../../../shared/titles/models/title_format.dart';
import '../../../shared/titles/models/title_view.dart';
import '../../../shared/titles/widgets/poster_hero.dart';
import '../../../shared/titles/widgets/poster_image.dart';

class DetailHeader extends StatelessWidget {
  const DetailHeader({
    super.key,
    required this.title,
    required this.heroTag,
    required this.posterVisible,
  });

  final TitleView title;
  final Object heroTag;

  /// False once the poster has scrolled out of view, so the page only fades.
  final ValueListenable<bool> posterVisible;

  static const _posterWidth = 112.0;
  static const _overlap = 48.0;

  /// Scroll offset at which the poster's bottom edge leaves the screen.
  static double posterBottom(MediaQueryData media) =>
      media.size.width * 9 / 16 +
      media.padding.top +
      _posterWidth * 3 / 2 -
      _overlap;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final backdropHeight = media.size.width * 9 / 16 + media.padding.top;
    final hasBackdrop = title.backdropPath != null;
    const posterHeight = _posterWidth * 3 / 2;
    final vote = title.voteAverage;
    final hasVote = vote != null && vote > 0 && title.voteCount > 0;
    final original = title.originalTitle;
    final showOriginal =
        original != null && original.isNotEmpty && original != title.title;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: backdropHeight,
          child: Stack(
            fit: StackFit.expand,
            children: [
              ColoredBox(
                color: AppColors.backdropFallback,
                child: PosterImage(
                  path: hasBackdrop ? title.backdropPath : title.posterPath,
                  title: '',
                  size: PosterSize.w780,
                  cacheWidth: media.size.width,
                  radius: 0,
                ),
              ),
              if (!hasBackdrop) const ColoredBox(color: AppColors.scrim),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.page),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: _posterWidth,
                height: posterHeight - _overlap,
                child: OverflowBox(
                  alignment: Alignment.topLeft,
                  minHeight: posterHeight,
                  maxHeight: posterHeight,
                  child: Transform.translate(
                    offset: const Offset(0, -_overlap),
                    child: SizedBox(
                      width: _posterWidth,
                      height: posterHeight,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(AppRadius.poster),
                          boxShadow: const [
                            BoxShadow(
                              color: AppColors.detailPosterShadow,
                              blurRadius: 16,
                              offset: Offset(0, 6),
                            ),
                          ],
                        ),
                        child: ValueListenableBuilder<bool>(
                          valueListenable: posterVisible,
                          builder: (_, visible, child) =>
                              HeroMode(enabled: visible, child: child!),
                          child: PosterHero(
                            tag: heroTag,
                            radius: AppRadius.poster,
                            child: PosterImage(
                              path: title.posterPath,
                              title: title.title,
                              cacheWidth: _posterWidth,
                              radius: 0,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpace.s16),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: AppSpace.s16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(title.title, style: AppText.title),
                      ),
                      if (showOriginal) ...[
                        const SizedBox(height: AppSpace.s4),
                        Text(original, style: AppText.subhead),
                      ],
                      if (metaLine(title).isNotEmpty) ...[
                        const SizedBox(height: AppSpace.s8),
                        Text(metaLine(title), style: AppText.subhead),
                      ],
                      if (hasVote) ...[
                        const SizedBox(height: AppSpace.s8),
                        Semantics(
                          label:
                              'Rated ${vote.toStringAsFixed(1)} out of 10 from '
                              '${voteCountLabel(title.voteCount)} votes',
                          excludeSemantics: true,
                          child: Row(
                            children: [
                              const Icon(
                                Icons.star_rounded,
                                size: 18,
                                color: AppColors.ink,
                              ),
                              const SizedBox(width: AppSpace.s4),
                              Text(
                                vote.toStringAsFixed(1),
                                style: AppText.headline,
                              ),
                              const SizedBox(width: AppSpace.s8),
                              Flexible(
                                child: Text(
                                  '${voteCountLabel(title.voteCount)} votes',
                                  style: AppText.subhead,
                                ),
                              ),
                            ],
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
      ],
    );
  }
}
