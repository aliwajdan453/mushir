import '../../../shared/titles/models/genre_labels.dart';
import '../../../shared/titles/models/taste_profile.dart';
import 'ask_ai_prompt.dart';
import 'ask_filters.dart';

const _genresShown = 3;
const _decadesShown = 2;
const _maxChars = 300;
final _letters = RegExp('[^a-z]');
final _anime = RegExp(r'\banime\b');
const _aliases = {
  'scifi': ['scifi', 'sciencefiction'],
};

/// What the user mostly watches and usually skips, or null for nothing.
/// Never says they skip something the [request] asks for.
String? tasteSentence(
  TasteProfile profile,
  String kind, {
  String request = '',
}) {
  final asked = parseAskFilters(request);
  final likes = [
    if (kind != AskKind.tv) _likes(profile.movie, 'movies'),
    if (kind != AskKind.movie) _likes(profile.tv, 'shows'),
  ];
  final skips = [
    if (kind != AskKind.tv) _skips(profile.movie, 'movies', asked, request),
    if (kind != AskKind.movie) _skips(profile.tv, 'shows', asked, request),
  ];
  final out = <String>[];
  for (final sentence in [...likes, ...skips]) {
    if (sentence == null) continue;
    final length = [...out, sentence].join(' ').length;
    if (length <= _maxChars || out.isEmpty) out.add(sentence);
  }
  return out.isEmpty ? null : out.join(' ');
}

String? _likes(KindTaste taste, String noun) {
  if (taste.isEmpty || taste.genreIds.isEmpty) return null;
  final genres = _list([
    for (final id in taste.genreIds.take(_genresShown))
      genreLabel(id).toLowerCase(),
  ]);
  final decades = [...taste.decades.take(_decadesShown)]..sort();
  final when = decades.isEmpty
      ? ''
      : ' from the ${_list([for (final d in decades) '${d}s'])}';
  return 'The user mostly watches $genres $noun$when.';
}

String? _skips(KindTaste taste, String noun, AskFilters asked, String request) {
  final genres = [
    for (final id in taste.avoidGenreIds)
      if (!_asksFor(asked, request, genreLabel(id)))
        genreLabel(id).toLowerCase(),
  ].take(_genresShown).toList();
  final languages = [
    for (final code in taste.avoidLanguages)
      if (asked.language != code) ?_languageName(code),
  ];
  final decades = [
    for (final d in taste.avoidDecades)
      if (!_inRange(asked, d)) d,
  ].take(_decadesShown).toList()..sort();
  final parts = [
    if (genres.isNotEmpty) '${_list(genres)} $noun',
    if (languages.isNotEmpty) '${_list(languages)} titles',
    if (decades.isNotEmpty)
      'titles from the ${_list([for (final d in decades) '${d}s'])}',
  ];
  return parts.isEmpty ? null : 'They usually skip ${_list(parts)}.';
}

bool _asksFor(AskFilters asked, String request, String label) {
  final name = label.toLowerCase().replaceAll(_letters, '');
  final concepts = [
    ...asked.genres,
    if (_anime.hasMatch(request.toLowerCase())) 'animation',
  ];
  return concepts.any((c) => (_aliases[c] ?? [c]).any(name.contains));
}

bool _inRange(AskFilters asked, int decade) {
  final from = asked.yearFrom;
  final to = asked.yearTo;
  if (from == null && to == null) return false;
  return decade + 9 >= (from ?? 0) && decade <= (to ?? 9999);
}

String? _languageName(String code) {
  final name = askLanguageName(code);
  return name == null ? null : '${name[0].toUpperCase()}${name.substring(1)}';
}

String _list(List<String> items) => items.length < 2
    ? items.join()
    : '${items.take(items.length - 1).join(', ')} and ${items.last}';
