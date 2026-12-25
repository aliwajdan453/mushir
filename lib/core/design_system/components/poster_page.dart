import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoRouteTransitionMixin;
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../foundations/app_motion.dart';

/// A page that fades in and out while the page below stays still.
class PosterPage<T> extends Page<T> {
  const PosterPage({
    required this.child,
    super.key,
    super.name,
    super.arguments,
    super.restorationId,
  });

  final Widget child;

  @override
  Route<T> createRoute(BuildContext context) => _PosterRoute<T>(this);
}

// Not a Material or Cupertino route mixin, so the page below never animates.
class _PosterRoute<T> extends PageRoute<T> {
  _PosterRoute(PosterPage<T> page) : super(settings: page);

  PosterPage<T> get _page => settings as PosterPage<T>;

  @override
  Duration get transitionDuration => AppMotion.page;

  @override
  Duration get reverseTransitionDuration => AppMotion.medium;

  @override
  bool get maintainState => true;

  @override
  Color? get barrierColor => null;

  @override
  String? get barrierLabel => null;

  @override
  bool canTransitionTo(TransitionRoute<dynamic> nextRoute) => false;

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => Semantics(
    scopesRoute: true,
    explicitChildNodes: true,
    child: _page.child,
  );

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (defaultTargetPlatform != TargetPlatform.iOS) {
      return FadeTransition(opacity: _fade(animation), child: child);
    }
    // One tree shape for both modes, or the swipe detector loses its state.
    final swiping = popGestureInProgress;
    return FadeTransition(
      opacity: swiping ? kAlwaysCompleteAnimation : _fade(animation),
      child: CupertinoRouteTransitionMixin.buildPageTransitions<T>(
        this,
        context,
        swiping ? animation : kAlwaysCompleteAnimation,
        kAlwaysDismissedAnimation,
        child,
      ),
    );
  }

  Animation<double> _fade(Animation<double> animation) =>
      animation.drive(CurveTween(curve: AppMotion.curve));
}
