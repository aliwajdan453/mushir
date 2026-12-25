import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/foundations/app_colors.dart';
import '../../../core/design_system/foundations/app_icons.dart';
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
    required this.scroll,
    required this.posterVisible,
  });

  final TitleView title;
  final Object heroTag;
  final ScrollController scroll;

  /// False once the poster has scrolled out of view, so the page only fades.
  final ValueListenable<bool> posterVisible;

  static const _posterWidth = 112.0;
  static const _overlap = 48.0;

  /// Scroll offset at which the poster's bottom edge leaves the screen.
  static double posterBottom(double width, double topPadding) =>
      width * 9 / 16 + topPadding + _posterWidth * 3 / 2 - _overlap;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final backdropHeight = width * 9 / 16 + MediaQuery.paddingOf(context).top;
    const posterHeight = _posterWidth * 3 / 2;
    final vote = title.voteAverage;
    final hasVote = vote != null && vote > 0 && title.voteCount > 0;
    final original = title.originalTitle;
    final showOriginal =
        original != null && original.isNotEmpty && original != title.title;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Backdrop(
          title: title,
          scroll: scroll,
          height: backdropHeight,
          width: width,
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
                              const AppIcon(
                                AppIcons.star,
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

/// Stretches on iOS overscroll and drifts slower than the page while it leaves.
class _Backdrop extends StatelessWidget {
  const _Backdrop({
    required this.title,
    required this.scroll,
    required this.height,
    required this.width,
  });

  final TitleView title;
  final ScrollController scroll;
  final double height;
  final double width;

  static const _parallax = 0.3;
  static const _extraShare = 0.15;

  double get _extra => height * _extraShare;

  Widget _moved(BuildContext context, Widget? child) {
    final offset = scroll.hasClients ? scroll.offset : 0.0;
    if (offset < 0) {
      return Transform.scale(
        scale: 1 - offset / height,
        alignment: Alignment.bottomCenter,
        child: child,
      );
    }
    return Transform.translate(
      offset: Offset(0, math.min(offset * _parallax, _extra)),
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return SizedBox(
        height: height,
        child: _BackdropArt(title: title, width: width),
      );
    }
    return SizedBox(
      height: height,
      child: ClipRect(
        clipper: _BackdropClipper(scroll),
        child: AnimatedBuilder(
          animation: scroll,
          builder: _moved,
          child: OverflowBox(
            alignment: Alignment.bottomCenter,
            minHeight: height + _extra,
            maxHeight: height + _extra,
            child: _BackdropArt(title: title, width: width),
          ),
        ),
      ),
    );
  }
}

class _BackdropArt extends StatelessWidget {
  const _BackdropArt({required this.title, required this.width});

  final TitleView title;
  final double width;

  @override
  Widget build(BuildContext context) {
    final hasBackdrop = title.backdropPath != null;
    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(
          color: AppColors.backdropFallback,
          child: PosterImage(
            path: hasBackdrop ? title.backdropPath : title.posterPath,
            title: '',
            size: PosterSize.w780,
            cacheWidth: width,
            radius: 0,
          ),
        ),
        if (!hasBackdrop) const ColoredBox(color: AppColors.scrim),
      ],
    );
  }
}

/// Clips to the backdrop, and lets the stretched image fill the overscroll gap.
class _BackdropClipper extends CustomClipper<Rect> {
  _BackdropClipper(this.scroll) : super(reclip: scroll);

  final ScrollController scroll;

  @override
  Rect getClip(Size size) {
    final offset = scroll.hasClients ? scroll.offset : 0.0;
    return Rect.fromLTRB(0, math.min(offset, 0), size.width, size.height);
  }

  @override
  bool shouldReclip(_BackdropClipper old) => old.scroll != scroll;
}
