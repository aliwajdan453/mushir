import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/physics.dart';

class DragSample {
  const DragSample(this.position, this.time);

  final Offset position;
  final Duration? time;
}

/// Velocity over the last ~90 ms of the drag, which is steadier than the
/// platform estimate for short flicks.
Offset releaseVelocity(List<DragSample> samples, DragEndDetails details) {
  if (samples.length >= 2) {
    final last = samples.last;
    DragSample? earlier;
    for (final sample in samples) {
      if (last.time != null &&
          sample.time != null &&
          (last.time! - sample.time!).inMilliseconds <= 90) {
        earlier = sample;
        break;
      }
    }
    earlier ??= samples.first;
    final ms = last.time == null || earlier.time == null
        ? 0
        : (last.time! - earlier.time!).inMilliseconds;
    if (ms > 0) {
      return Offset(
        (last.position.dx - earlier.position.dx) / ms * 1000,
        (last.position.dy - earlier.position.dy) / ms * 1000,
      );
    }
  }
  return details.velocity.pixelsPerSecond;
}

double projectDistance(double velocity) {
  const deceleration = 0.998;
  return (velocity / 1000) * deceleration / (1 - deceleration);
}

SpringDescription springDescription({
  required bool bounce,
  required double response,
}) {
  final omega = 2 * math.pi / response;
  final ratio = bounce ? 0.82 : 1.0;
  return SpringDescription(
    mass: 1,
    stiffness: omega * omega,
    damping: 2 * ratio * omega,
  );
}
