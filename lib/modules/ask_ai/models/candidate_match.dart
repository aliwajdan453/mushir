import '../../../shared/titles/models/title_match.dart';
import 'reply_parts.dart';
import 'title_ref.dart';

/// The offered title a reply line means: the same name, else the one with the
/// same year whose name holds or is held by the written one.
TitleRef? mapToCandidate(ReplyTitle written, List<TitleRef> candidates) {
  final wanted = normalizeTitle(written.title);
  if (wanted.isEmpty || candidates.isEmpty) return null;
  final named = [
    for (final c in candidates)
      if (normalizeTitle(c.title) == wanted) c,
  ];
  if (named.isNotEmpty) {
    return named.firstWhere(
      (c) => c.year == written.year,
      orElse: () => named.first,
    );
  }
  final year = written.year;
  if (year == null) return null;
  final close = [
    for (final c in candidates)
      if (c.year == year && _overlaps(normalizeTitle(c.title), wanted)) c,
  ];
  return close.length == 1 ? close.single : null;
}

bool _overlaps(String a, String b) =>
    a.isNotEmpty && b.isNotEmpty && (a.contains(b) || b.contains(a));
