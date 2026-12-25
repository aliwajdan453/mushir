import 'dart:math';

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movies_app/core/design_system/foundations/app_space.dart';
import 'package:movies_app/shared/titles/widgets/masonry_delegate.dart';
import 'package:movies_app/shared/titles/widgets/poster_grid.dart';

void main() {
  const width = 351.0;
  const cell = (width - 2 * AppSpace.s12) / 3;
  const factors = [1.5, 1.75, 1.6];

  SliverGridLayout layout() => const PosterMasonryDelegate().getLayout(
    const SliverConstraints(
      axisDirection: AxisDirection.down,
      growthDirection: GrowthDirection.forward,
      userScrollDirection: ScrollDirection.idle,
      scrollOffset: 0,
      precedingScrollExtent: 0,
      overlap: 0,
      remainingPaintExtent: 600,
      crossAxisExtent: width,
      crossAxisDirection: AxisDirection.right,
      viewportMainAxisExtent: 600,
      remainingCacheExtent: 600,
      cacheOrigin: 0,
    ),
  );

  // Independent column stacking, no closed form.
  List<SliverGridGeometry> brute(int count) {
    final tops = [0.0, 0.0, 0.0];
    final out = <SliverGridGeometry>[];
    for (var i = 0; i < count; i++) {
      final c = i % 3;
      final h = cell * factors[(i ~/ 3 + c) % 3];
      out.add(
        SliverGridGeometry(
          scrollOffset: tops[c],
          crossAxisOffset: c * (cell + AppSpace.s12),
          mainAxisExtent: h,
          crossAxisExtent: cell,
        ),
      );
      tops[c] += h + AppSpace.s12;
    }
    return out;
  }

  test('geometry matches independent column stacking', () {
    final l = layout();
    final expected = brute(120);
    for (var i = 0; i < 120; i++) {
      final g = l.getGeometryForChildIndex(i);
      expect(
        g.scrollOffset,
        closeTo(expected[i].scrollOffset, 1e-6),
        reason: '$i',
      );
      expect(g.crossAxisOffset, closeTo(expected[i].crossAxisOffset, 1e-6));
      expect(g.mainAxisExtent, closeTo(expected[i].mainAxisExtent, 1e-6));
      expect(g.crossAxisExtent, closeTo(cell, 1e-6));
    }
  });

  test('tiles never overlap and keep a 12 gap', () {
    final l = layout();
    for (var c = 0; c < 3; c++) {
      for (var r = 0; r < 20; r++) {
        final a = l.getGeometryForChildIndex(r * 3 + c);
        final b = l.getGeometryForChildIndex((r + 1) * 3 + c);
        expect(
          b.scrollOffset - a.trailingScrollOffset,
          closeTo(AppSpace.s12, 1e-6),
        );
      }
    }
  });

  test('columns line up again every 9 items', () {
    final l = layout();
    for (final i in [0, 9, 18, 27]) {
      final tops = [
        for (var c = 0; c < 3; c++)
          l.getGeometryForChildIndex(i + c).scrollOffset,
      ];
      expect(tops[1], closeTo(tops[0], 1e-6));
      expect(tops[2], closeTo(tops[0], 1e-6));
    }
  });

  test('min and max index at random offsets match brute force', () {
    final l = layout();
    const count = 300;
    final all = brute(count);
    final rnd = Random(7);
    for (var n = 0; n < 300; n++) {
      final offset = rnd.nextDouble() * 4000;
      final end = offset + rnd.nextDouble() * 900;
      final min = all.indexWhere((g) => g.trailingScrollOffset >= offset);
      final max = all.lastIndexWhere((g) => g.scrollOffset <= end);
      expect(
        l.getMinChildIndexForScrollOffset(offset),
        min,
        reason: 'min $offset',
      );
      expect(l.getMaxChildIndexForScrollOffset(end), max, reason: 'max $end');
    }
  });

  test('max scroll extent covers the tallest column with partial rows', () {
    final l = layout();
    expect(l.computeMaxScrollOffset(0), 0);
    for (final count in [1, 2, 3, 4, 5, 7, 8, 10, 31]) {
      final all = brute(count);
      final tallest = all.map((g) => g.trailingScrollOffset).reduce(max);
      expect(
        l.computeMaxScrollOffset(count),
        closeTo(tallest, 1e-6),
        reason: '$count',
      );
    }
  });

  test('decode width covers the tallest tile', () {
    expect(
      posterDecodeWidth(375),
      closeTo(posterCellWidth(375) * 1.75 / 1.5, 1e-6),
    );
  });
}
