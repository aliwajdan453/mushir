import 'dart:math' show min;

import 'ask_ai_prompt.dart';
import 'ask_filters.dart';

const _maxText = 80;
const _maxKeywords = 5;
const _maxGenres = 3;
const _maxMinutes = 600;
const _maxCount = 10;
const _firstYear = 1900;
const _nothing = {'any', 'none', 'null', 'nil', 'n/a', 'na', 'all', 'unknown'};
const _movieNames = {'movie', 'movies', 'film', 'films'};
const _tvNames = {
  'tv',
  'show',
  'shows',
  'series',
  'tv show',
  'tv shows',
  'tv series',
  'television',
};
final _listSplit = RegExp(r'[,;|]');
final _number = RegExp(r'-?\d+(?:\.\d+)?');
final _letters = RegExp('[a-z]+');
final _notGenre = RegExp(r'[^a-z\- ]');
final _genreGap = RegExp(r'[\s-]+');

/// What the model asked `search_catalog` for, after cleaning.
class SearchArgs {
  const SearchArgs({
    this.kind,
    this.genres = const [],
    this.excludeGenres = const [],
    this.person,
    this.similarTo,
    this.keywords = const [],
    this.language,
    this.yearFrom,
    this.yearTo,
    this.maxMinutes,
    this.count,
  });

  static const empty = SearchArgs();

  final String? kind;
  final List<String> genres;
  final List<String> excludeGenres;
  final String? person;
  final String? similarTo;
  final List<String> keywords;

  /// A name from [askLanguageNames].
  final String? language;
  final int? yearFrom;
  final int? yearTo;
  final int? maxMinutes;
  final int? count;

  /// Any narrowing; the kind and the count do not narrow.
  bool get hasFilters =>
      genres.isNotEmpty ||
      excludeGenres.isNotEmpty ||
      person != null ||
      similarTo != null ||
      keywords.isNotEmpty ||
      language != null ||
      yearFrom != null ||
      yearTo != null ||
      maxMinutes != null;

  AskFilters toFilters() => AskFilters(
    genres: genres,
    excluded: excludeGenres,
    yearFrom: yearFrom,
    yearTo: yearTo,
    maxRuntime: maxMinutes,
    language: language == null ? null : askLanguageCode(language!),
    like: similarTo,
    person: person,
    keywords: keywords,
  );
}

/// The model's raw tool arguments as clean ones. Anything unusable is
/// dropped; no JSON shape throws.
SearchArgs cleanSearchArgs(Object? raw, {DateTime? now}) {
  if (raw is! Map) return SearchArgs.empty;
  try {
    return _clean(raw, (now ?? DateTime.now()).year + 1);
  } on Object {
    return SearchArgs.empty;
  }
}

SearchArgs _clean(Map<Object?, Object?> raw, int lastYear) {
  final exclude = _genres(raw['exclude_genres']);
  var from = _year(raw['year_from'], lastYear);
  var to = _year(raw['year_to'], lastYear);
  if (from != null && to != null && from > to) (from, to) = (to, from);
  final minutes = _int(raw['max_minutes']);
  final count = _int(raw['count']);
  return SearchArgs(
    kind: _kind(_one(raw['kind'])),
    genres: [
      for (final g in _genres(raw['genres']))
        if (!exclude.contains(g)) g,
    ],
    excludeGenres: exclude,
    person: _one(raw['person']),
    similarTo: _one(raw['similar_to']),
    keywords: [for (final k in _list(raw['keywords'])) k.toLowerCase()]
        .take(_maxKeywords)
        .toList(),
    language: _language(_one(raw['language'])),
    yearFrom: from,
    yearTo: to,
    maxMinutes: _capped(minutes, _maxMinutes),
    count: _capped(count, _maxCount),
  );
}

int? _capped(int? value, int max) =>
    value == null || value < 1 ? null : min(value, max);

String? _text(Object? value) {
  if (value is! String) return null;
  final text = value.trim();
  if (text.isEmpty || _nothing.contains(text.toLowerCase())) return null;
  return text.length > _maxText ? text.substring(0, _maxText) : text;
}

/// A string, or the first usable item of a list.
String? _one(Object? value) {
  if (value is List) {
    for (final item in value) {
      final text = _text(item);
      if (text != null) return text;
    }
    return null;
  }
  return _text(value);
}

/// A list, or a comma-separated string; usable items only, no repeats.
List<String> _list(Object? value) {
  final items = value is String
      ? value.split(_listSplit)
      : value is List
      ? value
      : const <Object?>[];
  final out = <String>[];
  for (final item in items) {
    final text = _text(item);
    if (text != null && !out.contains(text)) out.add(text);
  }
  return out;
}

int? _int(Object? value) {
  num? number;
  if (value is num) {
    number = value;
  } else if (value is String) {
    final match = _number.firstMatch(value);
    number = match == null ? null : num.tryParse(match.group(0)!);
  }
  if (number == null || number.isNaN || number.isInfinite) return null;
  return number.round();
}

int? _year(Object? value, int lastYear) {
  final year = _int(value);
  return year != null && year >= _firstYear && year <= lastYear ? year : null;
}

List<String> _genres(Object? value) {
  final out = <String>[];
  for (final item in _list(value)) {
    final genre = _genre(item);
    if (genre != null && !out.contains(genre)) out.add(genre);
  }
  return out.take(_maxGenres).toList();
}

String? _genre(String item) {
  final word = item.toLowerCase().replaceAll(_notGenre, '').trim();
  if (word.isEmpty) return null;
  final singular = word.endsWith('ies')
      ? '${word.substring(0, word.length - 3)}y'
      : word.endsWith('s')
      ? word.substring(0, word.length - 1)
      : word;
  for (final candidate in {word, singular}) {
    final joined = candidate.replaceAll(_genreGap, '');
    if (askGenreNames.contains(joined)) return joined;
    final parsed = parseAskFilters(candidate).genres;
    if (parsed.isNotEmpty) return parsed.first;
  }
  return null;
}

String? _kind(String? text) {
  if (text == null) return null;
  final word = text.toLowerCase();
  if (_movieNames.contains(word)) return AskKind.movie;
  if (_tvNames.contains(word)) return AskKind.tv;
  final read = askKindOf(word);
  return read == AskKind.any ? null : read;
}

String? _language(String? text) {
  if (text == null) return null;
  for (final m in _letters.allMatches(text.toLowerCase())) {
    final word = m.group(0)!;
    if (askLanguageNames.contains(word)) return word;
    final name = askLanguageName(word);
    if (name != null) return name;
  }
  return null;
}

/// The arguments the search really used, for the action line.
Map<String, Object?> searchArgsOf({
  required String kind,
  required AskFilters filters,
  required int count,
}) {
  final code = filters.language;
  final language = code == null ? null : askLanguageName(code);
  return {
    if (kind != AskKind.any) 'kind': kind,
    if (filters.genres.isNotEmpty) 'genres': filters.genres,
    if (filters.excluded.isNotEmpty) 'exclude_genres': filters.excluded,
    'person': ?filters.person,
    'similar_to': ?filters.like,
    if (filters.keywords.isNotEmpty) 'keywords': filters.keywords,
    'language': ?language,
    'year_from': ?filters.yearFrom,
    'year_to': ?filters.yearTo,
    'max_minutes': ?filters.maxRuntime,
    'count': count,
  };
}

/// The title and year of a `get_title_details` call; null when unusable.
({String? title, int? year}) cleanDetailsArgs(Object? raw, {DateTime? now}) {
  if (raw is! Map) return (title: null, year: null);
  try {
    final lastYear = (now ?? DateTime.now()).year + 1;
    return (title: _one(raw['title']), year: _year(raw['year'], lastYear));
  } on Object {
    return (title: null, year: null);
  }
}
