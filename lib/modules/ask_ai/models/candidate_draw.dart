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
