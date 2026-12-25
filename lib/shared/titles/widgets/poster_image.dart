import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/components/shimmer.dart';
import '../../../core/design_system/foundations/app_colors.dart';
import '../../../core/design_system/foundations/app_motion.dart';
import '../../../core/design_system/foundations/app_space.dart';
import '../../../core/design_system/foundations/app_text.dart';
import '../../../core/images/poster_cache.dart';
import '../models/title_format.dart';

/// [cacheWidth] is the displayed logical width; it bounds decoded size.
class PosterImage extends StatelessWidget {
  const PosterImage({
    super.key,
    required this.path,
    required this.title,
    this.size = PosterSize.w342,
    this.cacheWidth = 120,
    this.radius = AppRadius.poster,
    this.fit = BoxFit.cover,
    this.opacity = 1,
  });

  final String? path;
  final String title;
  final PosterSize size;
  final double cacheWidth;
  final double radius;
  final BoxFit fit;

  /// Dims the poster without a saveLayer.
  final double opacity;

  @override
  Widget build(BuildContext context) {
    final url = imageUrl(path, size);
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final content = url == null
        ? _DimmedPlaceholder(title: title, opacity: opacity)
        : CachedNetworkImage(
            imageUrl: url,
            cacheManager: posterCache,
            fit: fit,
            color: opacity < 1 ? Color.fromRGBO(255, 255, 255, opacity) : null,
            colorBlendMode: opacity < 1 ? BlendMode.modulate : null,
            width: double.infinity,
            height: double.infinity,
            memCacheWidth: (cacheWidth * dpr).round(),
            fadeInDuration: AppMotion.of(context, AppMotion.quick),
            fadeOutDuration: Duration.zero,
            placeholder: (_, _) => const Shimmer(),
            errorWidget: (_, _, _) => PosterPlaceholder(title: title),
          );
    if (radius == 0) return content;
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: content,
    );
  }
}

class _DimmedPlaceholder extends StatelessWidget {
  const _DimmedPlaceholder({required this.title, required this.opacity});

  final String title;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    if (opacity >= 1) return PosterPlaceholder(title: title);
    return Stack(
      fit: StackFit.expand,
      children: [
        PosterPlaceholder(title: title),
        ColoredBox(color: AppColors.canvas.withValues(alpha: 1 - opacity)),
      ],
    );
  }
}

class PosterPlaceholder extends StatelessWidget {
  const PosterPlaceholder({super.key, required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppColors.placeholder,
      child: ClipRect(
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.s8),
          child: Center(
            child: Text(
              title,
              textAlign: TextAlign.center,
              maxLines: 5,
              overflow: TextOverflow.ellipsis,
              style: AppText.caption.copyWith(color: AppColors.ink),
            ),
          ),
        ),
      ),
    );
  }
}

void precachePoster(BuildContext context, String? path, double cacheWidth) {
  final url = imageUrl(path, PosterSize.w500);
  if (url == null) return;
  final dpr = MediaQuery.devicePixelRatioOf(context);
  precacheImage(
    ResizeImage.resizeIfNeeded(
      (cacheWidth * dpr).round(),
      null,
      CachedNetworkImageProvider(url, cacheManager: posterCache),
    ),
    context,
    // Preloading is best effort; the visible image handles its own error.
    onError: (_, _) {},
  );
}
