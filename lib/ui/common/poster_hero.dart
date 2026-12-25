import 'package:material_ui/material_ui.dart';

/// Hero that is skipped when the user asked for reduced motion.
///
/// It owns the rounded clip of its poster ([radius]); the child must not clip
/// itself. During a flight the clip radius moves between the radii of the two
/// heroes, so the poster never flies square or snaps at landing.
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

  /// Keeps the poster visible in the source while a copy flies, so the
  /// surrounding card does not show a hole.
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
      transitionOnUserGestures: true,
      placeholderBuilder: keepInPlace
          ? (_, size, child) => SizedBox.fromSize(size: size, child: child)
          : null,
      flightShuttleBuilder: (_, animation, direction, fromContext, toContext) {
        final from = _of(fromContext);
        final to = _of(toContext);
        // The route animation runs 0 (list side) to 1 (detail side) in both
        // directions. On push the from-hero is the list one, on pop the detail.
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
