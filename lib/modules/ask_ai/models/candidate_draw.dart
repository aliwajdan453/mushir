import 'dart:math';

/// Alternates between the lists, best first, so no kind crowds out the other.
List<T> interleave<T>(List<List<T>> lists) {
  final out = <T>[];
  for (var i = 0; lists.any((l) => i < l.length); i++) {
    for (final list in lists) {
      if (i < list.length) out.add(list[i]);
    }
  }
  return out;
}

const _topBias = 0.7;

/// Draws [count] of the first [pool] titles of [ranked], leaning to the top,
/// then shuffles them because the model favours early lines. [seed] makes the
/// draw repeatable.
List<T> drawCandidates<T>(
  List<T> ranked, {
  required int seed,
  int pool = 120,
  int count = 50,
}) {
  final random = Random(seed);
  final left = ranked.take(pool).toList();
  final drawn = <T>[];
  while (drawn.length < count && left.isNotEmpty) {
    final weights = [
      for (var i = 0; i < left.length; i++)
        1 - _topBias * i / max(1, left.length - 1),
    ];
    var at = random.nextDouble() * weights.reduce((a, b) => a + b);
    var pick = 0;
    for (; pick < left.length - 1; pick++) {
      at -= weights[pick];
      if (at < 0) break;
    }
    drawn.add(left.removeAt(pick));
  }
  return drawn..shuffle(random);
}
