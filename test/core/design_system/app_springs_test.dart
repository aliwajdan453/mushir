import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:movies_app/core/design_system/foundations/app_springs.dart';

void main() {
  test('spring derives stiffness and damping from response', () {
    final s = AppSprings.spring(response: 0.5, damping: 0.8);
    const omega = 2 * math.pi / 0.5;
    expect(s.mass, 1);
    expect(s.stiffness, closeTo(omega * omega, 1e-9));
    expect(s.damping, closeTo(2 * 0.8 * omega, 1e-9));
  });

  test('named springs use the agreed damping', () {
    expect(AppSprings.settle.damping, closeTo(2 * 2 * math.pi / 0.34, 1e-9));
    expect(
      AppSprings.flick.damping,
      closeTo(2 * 0.82 * 2 * math.pi / 0.28, 1e-9),
    );
  });

  test('projectDistance decays exponentially', () {
    expect(AppSprings.projectDistance(0), 0);
    expect(AppSprings.projectDistance(1000), closeTo(0.998 / 0.002, 1e-9));
    expect(AppSprings.projectDistance(-1000), closeTo(-499, 1e-9));
  });

  test('rubberBand is zero at rest, signed and bounded', () {
    expect(AppSprings.rubberBand(0, 400), 0);
    expect(
      AppSprings.rubberBand(100, 400),
      closeTo(100 * 400 * 0.55 / (400 + 55), 1e-9),
    );
    expect(AppSprings.rubberBand(-100, 400), lessThan(0));
    expect(AppSprings.rubberBand(1e6, 400), lessThan(400));
  });
}
