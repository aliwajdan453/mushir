import 'package:material_ui/material_ui.dart';

/// Owns the rounded clip of the poster ([radius]); the child must not clip.
class PosterHero extends StatelessWidget {
  const PosterHero({
    super.key,
    required this.tag,
    required this.radius,
    required this.child,
    this.keepInPlace = false,
  });

  final Object tag;
  final double radius;
  final Widget child;

  /// Keeps the poster visible in the source while a copy flies.
  final bool keepInPlace;

  Widget _clipped(Widget child) =>
      ClipRRect(borderRadius: BorderRadius.circular(radius), child: child);

  static PosterHero _of(BuildContext heroContext) =>
      heroContext.findAncestorWidgetOfExactType<PosterHero>()!;

  @override
  Widget build(BuildContext context) {
    final clipped = _clipped(child);
    if (MediaQuery.disableAnimationsOf(context)) return clipped;
    return Hero(
      tag: tag,
      // Straight path; a swipe-back drags the page and the poster does not fly.
      createRectTween: (begin, end) => RectTween(begin: begin, end: end),
      placeholderBuilder: keepInPlace
          ? (_, size, child) => SizedBox.fromSize(size: size, child: child)
          : null,
      flightShuttleBuilder: (_, animation, direction, fromContext, toContext) {
        final from = _of(fromContext);
        final to = _of(toContext);
        // Route runs 0 (list) to 1 (detail) both ways; on pop from is detail.
        final push = direction == HeroFlightDirection.push;
        final listRadius = (push ? from : to).radius;
        final detailRadius = (push ? to : from).radius;
        return AnimatedBuilder(
          animation: animation,
          child: to.child,
          builder: (_, child) => ClipRRect(
            key: const ValueKey('poster-hero-shuttle'),
            borderRadius: BorderRadius.circular(
              listRadius + (detailRadius - listRadius) * animation.value,
            ),
            child: child,
          ),
        );
      },
      child: clipped,
    );
  }
}
