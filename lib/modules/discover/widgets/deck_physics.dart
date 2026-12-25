import 'package:flutter/gestures.dart';

class DragSample {
  const DragSample(this.position, this.time);

  final Offset position;
  final Duration? time;
}

/// Velocity over the last ~90 ms; steadier than the platform one for flicks.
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
