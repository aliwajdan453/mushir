import 'dart:math' as math;

import 'package:flutter/rendering.dart';

import '../../../core/design_system/foundations/app_space.dart';

/// Tile heights as a multiple of the cell width, by `(row + column) % 3`.
const posterMasonryFactors = [1.5, 1.75, 1.6];

/// Three columns of different tile heights; every 3 rows the columns line up.
class PosterMasonryDelegate extends SliverGridDelegate {
  const PosterMasonryDelegate();

  @override
  SliverGridLayout getLayout(SliverConstraints constraints) {
    final cell = (constraints.crossAxisExtent - 2 * AppSpace.s12) / 3;
    return _MasonryLayout(cell);
  }

  @override
  bool shouldRelayout(PosterMasonryDelegate oldDelegate) => false;
}

class _MasonryLayout extends SliverGridLayout {
  _MasonryLayout(this.cell)
    : _period =
          posterMasonryFactors.reduce((a, b) => a + b) * cell +
          3 * AppSpace.s12;

  final double cell;
  // Height of 3 rows in one column, gaps included.
  final double _period;

  double _height(int row, int column) =>
      cell * posterMasonryFactors[(row + column) % 3];

  double _top(int row, int column) {
    var top = (row ~/ 3) * _period;
    for (var r = row - row % 3; r < row; r++) {
      top += _height(r, column) + AppSpace.s12;
    }
    return top;
  }

  // Smallest row in the column whose bottom edge reaches the offset.
  int _firstRow(double offset, int column) {
    final base = math.max(0, (offset / _period).floor()) * 3;
    for (var row = base; row < base + 3; row++) {
      if (_top(row, column) + _height(row, column) >= offset) return row;
    }
    return base + 3;
  }

  // Largest row in the column whose top edge is at or before the offset.
  int _lastRow(double offset, int column) {
    final base = math.max(0, (offset / _period).floor()) * 3;
    var last = base;
    for (var row = base; row < base + 3; row++) {
      if (_top(row, column) <= offset) last = row;
    }
    return last;
  }

  @override
  int getMinChildIndexForScrollOffset(double scrollOffset) {
    var best = -1;
    for (var c = 0; c < 3; c++) {
      final index = _firstRow(scrollOffset, c) * 3 + c;
      if (best < 0 || index < best) best = index;
    }
    return best;
  }

  @override
  int getMaxChildIndexForScrollOffset(double scrollOffset) {
    var best = 0;
    for (var c = 0; c < 3; c++) {
      best = math.max(best, _lastRow(scrollOffset, c) * 3 + c);
    }
    return best;
  }

  @override
  SliverGridGeometry getGeometryForChildIndex(int index) {
    final row = index ~/ 3;
    final column = index % 3;
    return SliverGridGeometry(
      scrollOffset: _top(row, column),
      crossAxisOffset: column * (cell + AppSpace.s12),
      mainAxisExtent: _height(row, column),
      crossAxisExtent: cell,
    );
  }

  @override
  double computeMaxScrollOffset(int childCount) {
    if (childCount <= 0) return 0;
    var max = 0.0;
    for (var c = 0; c < math.min(3, childCount); c++) {
      final rows = (childCount - c + 2) ~/ 3;
      final row = rows - 1;
      max = math.max(max, _top(row, c) + _height(row, c));
    }
    return max;
  }
}
