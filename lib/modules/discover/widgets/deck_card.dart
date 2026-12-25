import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/foundations/app_colors.dart';
import '../../../core/design_system/foundations/app_space.dart';
import '../../../core/design_system/foundations/app_text.dart';
import '../../../shared/titles/models/title_format.dart';
import '../../../shared/titles/models/title_view.dart';
import '../../../shared/titles/widgets/poster_hero.dart';
import '../../../shared/titles/widgets/poster_image.dart';

/// One card of the swipe deck. [stamp] is -1..1 (pass .. watched).
class DeckCard extends StatelessWidget {
  const DeckCard({
    super.key,
    required this.title,
    required this.width,
    this.stamp = 0,
    this.heroTag,
  });

  final TitleView title;
  final double width;
  final double stamp;
  final Object? heroTag;

  @override
  Widget build(BuildContext context) {
    final meta = [
      ?yearLabel(title.releaseDate, title.year),
      if (title.voteAverage != null && title.voteAverage! > 0)
        title.voteAverage!.toStringAsFixed(1),
    ].join('  ·  ');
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
            color: Color(0x1F000000),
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
            // Scrim only so the caption stays legible on any poster.
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x00000000), Color(0xB3000000)],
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
            if (stamp.abs() > 0.15)
              Positioned(
                top: AppSpace.s20,
                left: stamp > 0 ? AppSpace.s20 : null,
                right: stamp < 0 ? AppSpace.s20 : null,
                child: Opacity(
                  opacity: stamp.abs().clamp(0.0, 1.0),
                  child: _Stamp(label: stamp > 0 ? 'WATCHED' : 'PASS'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Stamp extends StatelessWidget {
  const _Stamp({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.poster),
        border: Border.all(color: AppColors.onDark, width: 2),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpace.s12,
          vertical: AppSpace.s4,
        ),
        child: Text(
          label,
          style: const TextStyle(
            fontFamily: 'PlusJakartaSans',
            color: AppColors.onDark,
            fontSize: 18,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.2,
          ),
        ),
      ),
    );
  }
}
