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

final _trailingYear = RegExp(r'\s*[(\[]?(?:18|19|20)\d\d[)\]]?$');

/// For remembering what a reply named: [mapToCandidate], else the one offered
/// title with that name, whatever year the model wrote.
TitleRef? mapSuggestedTitle(ReplyTitle written, List<TitleRef> offered) {
  final hit = mapToCandidate(written, offered);
  if (hit != null) return hit;
  final wanted = normalizeTitle(written.title.replaceFirst(_trailingYear, ''));
  if (wanted.isEmpty) return null;
  final named = [
    for (final c in offered)
      if (normalizeTitle(c.title) == wanted) c,
  ];
  return named.length == 1 ? named.single : null;
}
