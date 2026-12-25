import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'platform_widget.dart';

/// Springs defined by damping ratio and response (seconds), as Apple does.
abstract final class AppSprings {
  static SpringDescription spring({
    required double response,
    double damping = 1,
  }) {
    final omega = 2 * math.pi / response;
    return SpringDescription(
      mass: 1,
      stiffness: omega * omega,
      damping: 2 * damping * omega,
    );
  }

  static final settle = spring(response: 0.34);
  static final flick = spring(response: 0.28, damping: 0.82);
  static final press = spring(response: 0.2);
  static final sheet = spring(response: 0.3, damping: 0.8);

  static SpringDescription pressOf(BuildContext context) =>
      context.isCupertino ? press : Springs.expressiveFastSpatial;

  static double projectDistance(double velocity) {
    const deceleration = 0.998;
    return (velocity / 1000) * deceleration / (1 - deceleration);
  }

  static double rubberBand(
    double overshoot,
    double dimension, [
    double constant = 0.55,
  ]) =>
      overshoot *
      dimension *
      constant /
      (dimension + constant * overshoot.abs());
}
