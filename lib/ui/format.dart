import 'package:movies_app/data/title_view.dart';

enum PosterSize {
  w185('w185'),
  w342('w342'),
  w500('w500'),
  w780('w780');

  const PosterSize(this.segment);
  final String segment;
}

String? imageUrl(String? path, PosterSize size) => path == null || path.isEmpty
    ? null
    : 'https://image.tmdb.org/t/p/${size.segment}$path';

/// "2h 14m", "45m", "2h". Null when unknown or non-positive.
String? runtimeLabel(int? minutes) {
  if (minutes == null || minutes <= 0) return null;
  final h = minutes ~/ 60;
  final m = minutes % 60;
  if (h == 0) return '${m}m';
  return m == 0 ? '${h}h' : '${h}h ${m}m';
}

String? yearLabel(String? releaseDate, int? year) {
  if (year != null && year > 0) return '$year';
  if (releaseDate != null && releaseDate.length >= 4) {
    return releaseDate.substring(0, 4);
  }
  return null;
}

String _plural(int n, String one) => n == 1 ? '$n $one' : '$n ${one}s';

/// "2021 · 2h 14m" for movies, "2021 · 3 seasons · 28 episodes" for shows.
String metaLine(TitleView t, {bool includeType = false}) {
  final parts = <String>[
    if (includeType) t.type == 'tv' ? 'Show' : 'Movie',
    ?yearLabel(t.releaseDate, t.year),
    if (t.type == 'tv') ...[
      if (t.seasons != null && t.seasons! > 0) _plural(t.seasons!, 'season'),
      if (t.episodes != null && t.episodes! > 0)
        _plural(t.episodes!, 'episode'),
    ] else
      ?runtimeLabel(t.runtime),
  ];
  return parts.join('  ·  ');
}

String voteCountLabel(int votes) {
  final s = votes.toString();
  final buf = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) buf.write(',');
    buf.write(s[i]);
  }
  return buf.toString();
}

/// Spoken label for a poster tile.
String titleSemantics(String title, String? year, {String? status}) =>
    [title, ?year, ?status].join(', ');
