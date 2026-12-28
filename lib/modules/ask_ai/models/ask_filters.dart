import 'dart:math';

import '../../../shared/titles/models/suggestion_query.dart';
import 'ask_ai_prompt.dart';
import 'ask_person.dart';

/// Genre words and the TMDB ids they mean for movies and for shows. A kind
/// with no genre for a word is not filtered by it.
final _genres = <String, ({RegExp words, List<int> movie, List<int> tv})>{
  'comedy': (
    words: _w(
      r'funn(?:y|ier|iest)|comed(?:y|ies)|hilarious|laugh\w*|sitcoms?|rom-?coms?',
    ),
    movie: [35],
    tv: [35],
  ),
  'horror': (
    words: _w(
      r'scar(?:y|ier|iest)|horror|creep(?:y|ier|iest)|spook(?:y|ier|iest)|frightening|terrifying',
    ),
    movie: [27],
    tv: [],
  ),
  'romance': (
    words: _w(r'romantic|romance|rom-?coms?|love stor(?:y|ies)'),
    movie: [10749],
    tv: [],
  ),
  'scifi': (words: _w(r'sci-?fi|science fiction'), movie: [878], tv: [10765]),
  'animation': (
    words: _w(r'animated|animation|cartoons?'),
    movie: [16],
    tv: [16],
  ),
  'thriller': (words: _w(r'thrillers?|suspense\w*'), movie: [53], tv: []),
  'crime': (words: _w(r'crime|gangster|heist'), movie: [80], tv: [80]),
  'documentary': (
    words: _w(r'documentar(?:y|ies)|docs?'),
    movie: [99],
    tv: [99],
  ),
  'family': (
    words: _w(r'family|kids?|children\w*'),
    movie: [10751],
    tv: [10751, 10762],
  ),
  'war': (words: _w(r'war'), movie: [10752], tv: [10768]),
  'western': (words: _w(r'westerns?'), movie: [37], tv: [37]),
  'fantasy': (words: _w(r'fantasy'), movie: [14], tv: [10765]),
  'mystery': (
    words: _w(r'mystery|mysteries|whodunn?its?'),
    movie: [9648],
    tv: [9648],
  ),
  'action': (words: _w(r'action'), movie: [28], tv: [10759]),
  'adventure': (words: _w(r'adventures?'), movie: [12], tv: [10759]),
  'drama': (
    words: _w(r'dramas?|dramatic|sad(?:der|dest)'),
    movie: [18],
    tv: [18],
  ),
  'history': (words: _w(r'history|historical'), movie: [36], tv: []),
};

const _languages = <String, String>{
  'korean': 'ko',
  'hindi': 'hi',
  'bollywood': 'hi',
  'japanese': 'ja',
  'turkish': 'tr',
  'urdu': 'ur',
  'french': 'fr',
  'spanish': 'es',
  'german': 'de',
  'italian': 'it',
  'chinese': 'zh',
  'mandarin': 'zh',
  'russian': 'ru',
  'arabic': 'ar',
  'thai': 'th',
  'tamil': 'ta',
  'telugu': 'te',
  'portuguese': 'pt',
  'swedish': 'sv',
  'danish': 'da',
  'persian': 'fa',
  'polish': 'pl',
  'dutch': 'nl',
};

RegExp _w(String words) => RegExp('\\b(?:$words)\\b');

/// Show genres TMDB lacks are asked for through these keywords instead.
const _tvKeywords = <String, List<String>>{
  'horror': [
    'horror',
    'supernatural',
    'ghost',
    'haunted',
    'vampire',
    'zombie',
    'demon',
    'slasher',
  ],
  'thriller': ['thriller', 'psychological thriller', 'serial killer'],
  'romance': ['romance', 'love triangle', 'romantic comedy'],
  'history': ['history', 'historical', 'world war ii', 'medieval'],
};

/// The genre names a search may use.
final List<String> askGenreNames = List.unmodifiable(_genres.keys);

/// Where each genre concept's words sit in [text] (lower case).
List<({String genre, int start, int end})> askGenreWords(String text) => [
  for (final e in _genres.entries)
    for (final m in e.value.words.allMatches(text))
      (genre: e.key, start: m.start, end: m.end),
];

/// The language names a search may use.
final List<String> askLanguageNames = List.unmodifiable(_languages.keys);

/// The TMDB language code for [name], or null when it is not known.
String? askLanguageCode(String name) => _languages[name.trim().toLowerCase()];

/// The language name for a TMDB [code], or null.
String? askLanguageName(String code) {
  for (final e in _languages.entries) {
    if (e.value == code) return e.key;
  }
  return null;
}

final _filterWords = [for (final g in _genres.values) g.words];

bool _isFilterWord(String word) =>
    _languages.containsKey(word) || _filterWords.any((w) => w.hasMatch(word));

const _negators = {'not', 'no', 'without', 'non', 'avoid', 'nothing', 'never'};
const _recentYears = 3;
const _shortMinutes = 99;
final _word = RegExp(r"[a-z0-9'-]+");
final _decade = RegExp(r"\b(?:(19|20)?(\d)0)'?s\b");
final _fromYear = RegExp(
  r'\b(?:from|since|after|newer than)\s+(?:the\s+)?(?:year\s+)?((?:19|20)\d\d)\b',
);
final _beforeYear = RegExp(
  r'\b(?:before|until|older than|prior to)\s+(?:the\s+)?((?:19|20)\d\d)\b',
);
final _plainYear = RegExp(r'\b((?:19|20)\d\d)\b');
final _recent = RegExp(r'\b(?:new|newer|recent|latest|modern)\b');
final _short = RegExp(r'\b(?:short|shorter|quick|brief)\b');
final _maxLength = RegExp(
  r'\b(?:under|less than|below|shorter than|within|max(?:imum)?(?: of)?|no more than|at most|up to)\s+(?:(\d+(?:\.\d+)?)|(an?|one|two|three|four))\s*(hours?|hrs?|h|minutes?|mins?|m)\b(\s+and\s+a\s+half)?',
);
const _hourWords = {'a': 1, 'an': 1, 'one': 1, 'two': 2, 'three': 3, 'four': 4};
final _like = RegExp(
  r'(\b(?:like|similar to|reminds? me of)\s+)(.+?)(?:\s*[?.!,;]|\s+(?:but|set|which)\b|$)',
);
const _likeSkip = {'a', 'an', 'this', 'that', 'it', 'some', 'any'};
const _likeFiller = {
  'one', 'ones', 'other', 'first', 'last', 'previous', 'same', 'movie', //
  'film', 'show', 'series', 'thing', 'things', 'way', 'that', 'this', 'those',
  'these',
};
final _likeYearTail = RegExp(
  r"\s+(?:from|in|since|after|before|during|of)\s+(?:the\s+)?(?:(?:19|20)\d\d|(?:(?:19|20)?\d0)'?s)\b",
);
final _edgeQuotes = RegExp(r'^["“*_]+|["”*_]+$');
// Lower case only: "Scary Movie" is a title, "scary movies" is not.
final _mediaSuffix = RegExp(r'\s+(?:movies?|films?|shows?|series)$');

/// What the user narrowed a suggestion request down to.
class AskFilters {
  const AskFilters({
    this.genres = const [],
    this.excluded = const [],
    this.yearFrom,
    this.yearTo,
    this.maxRuntime,
    this.language,
    this.like,
    this.person,
    this.keywords = const [],
    this.excludedKeywords = const [],
  });

  /// Genre concepts, in the order they were asked.
  final List<String> genres;
  final List<String> excluded;
  final int? yearFrom;
  final int? yearTo;
  final int? maxRuntime;
  final String? language;

  /// The title the user wants more like, as written.
  final String? like;

  /// A cast or director name, as written.
  final String? person;

  /// Words a title's keywords may hold; any one will do.
  final List<String> keywords;

  /// Keywords a title must not have; never relaxed.
  final List<String> excludedKeywords;

  static const none = AskFilters();

  bool get isEmpty =>
      genres.isEmpty &&
      excluded.isEmpty &&
      yearFrom == null &&
      yearTo == null &&
      maxRuntime == null &&
      language == null &&
      like == null &&
      person == null &&
      keywords.isEmpty;

  /// One more softer rule dropped (keywords, length, year, language, second
  /// genre), or null when only kind, person and excluded genres are left.
  AskFilters? relaxed() => relaxStep()?.filters;

  /// [relaxed] with the name of the rule it dropped.
  ({AskFilters filters, String label})? relaxStep() {
    if (keywords.isNotEmpty) {
      return (filters: _copy(keywords: const []), label: 'keywords');
    }
    if (maxRuntime != null) {
      return (filters: _copy(maxRuntime: null), label: 'length');
    }
    if (yearFrom != null || yearTo != null) {
      return (filters: _copy(yearFrom: null, yearTo: null), label: 'year');
    }
    if (language != null) {
      return (filters: _copy(language: null), label: 'language');
    }
    if (genres.length > 1) {
      return (
        filters: _copy(genres: genres.take(1).toList()),
        label: 'second genre',
      );
    }
    return null;
  }

  /// These filters also leaving out the genres [genres] (unless asked for)
  /// and titles with any of [keywords].
  AskFilters avoiding({
    List<String> genres = const [],
    List<String> keywords = const [],
  }) => AskFilters(
    genres: this.genres,
    excluded: {
      ...excluded,
      for (final g in genres)
        if (!this.genres.contains(g)) g,
    }.toList(),
    yearFrom: yearFrom,
    yearTo: yearTo,
    maxRuntime: maxRuntime,
    language: language,
    like: like,
    person: person,
    keywords: this.keywords,
    excludedKeywords: {...excludedKeywords, ...keywords}.toList(),
  );

  /// These filters without the person.
  AskFilters withoutPerson() => _copy(person: null);

  AskFilters _copy({
    List<String>? genres,
    List<String>? keywords,
    Object? yearFrom = _keep,
    Object? yearTo = _keep,
    Object? maxRuntime = _keep,
    Object? language = _keep,
    Object? person = _keep,
  }) => AskFilters(
    genres: genres ?? this.genres,
    excluded: excluded,
    yearFrom: identical(yearFrom, _keep) ? this.yearFrom : yearFrom as int?,
    yearTo: identical(yearTo, _keep) ? this.yearTo : yearTo as int?,
    maxRuntime: identical(maxRuntime, _keep)
        ? this.maxRuntime
        : maxRuntime as int?,
    language: identical(language, _keep) ? this.language : language as String?,
    like: like,
    person: identical(person, _keep) ? this.person : person as String?,
    keywords: keywords ?? this.keywords,
    excludedKeywords: excludedKeywords,
  );

  /// This request's rules on top of [earlier] ones, for a follow-up.
  AskFilters over(AskFilters earlier) => AskFilters(
    genres: [
      ...earlier.genres,
      for (final g in genres)
        if (!earlier.genres.contains(g)) g,
    ],
    excluded: {...earlier.excluded, ...excluded}.toList(),
    yearFrom: yearFrom ?? (yearTo == null ? earlier.yearFrom : null),
    yearTo: yearTo ?? (yearFrom == null ? earlier.yearTo : null),
    maxRuntime: maxRuntime ?? earlier.maxRuntime,
    language: language ?? earlier.language,
    like: like ?? earlier.like,
    person: person ?? earlier.person,
    keywords: {...earlier.keywords, ...keywords}.toList(),
    excludedKeywords: {
      ...earlier.excludedKeywords,
      ...excludedKeywords,
    }.toList(),
  );

  /// The database rules for one kind of title ('movie' or 'tv').
  SuggestionQuery queryFor(
    String type, {
    Set<int> exclude = const {},
    ({int id, String type})? relatedTo,
  }) {
    List<int> ids(String concept) {
      final entry = _genres[concept]!;
      return type == AskKind.tv ? entry.tv : entry.movie;
    }

    return SuggestionQuery(
      type: type,
      genreGroups: [
        for (final g in genres)
          if (ids(g).isNotEmpty) ids(g),
      ],
      excludedGenres: [for (final g in excluded) ...ids(g)],
      yearFrom: yearFrom,
      yearTo: yearTo,
      maxRuntime: type == AskKind.tv ? null : maxRuntime,
      language: language,
      person: person,
      keywords: {
        ...keywords,
        if (type == AskKind.tv)
          for (final g in genres)
            if (ids(g).isEmpty) ...?_tvKeywords[g],
      }.toList(),
      excludedKeywords: excludedKeywords,
      relatedTo: relatedTo,
      exclude: exclude,
    );
  }
}

const _keep = Object();

/// Reads genre, era, length, language, person and "like X" from [message].
/// [now] only matters for "new" and "recent".
AskFilters parseAskFilters(String message, {DateTime? now}) {
  final person = personIn(message, _isFilterWord);
  final like = _likeOf(message, personAt: person?.start);
  // Names and the liked title carry no filters of their own.
  var rest = message;
  final cuts = [
    ?like?.span,
    if (person != null) (start: person.start, end: person.end),
  ]..sort((a, b) => b.start.compareTo(a.start));
  for (final cut in cuts) {
    rest = rest.replaceRange(cut.start, cut.end, ' ');
  }
  final text = rest.toLowerCase();
  final genres = _genresOf(text);
  final years = _yearsOf(text, (now ?? DateTime.now()).year);
  return AskFilters(
    genres: genres.genres,
    excluded: genres.excluded,
    yearFrom: years.$1,
    yearTo: years.$2,
    maxRuntime:
        _maxRuntimeOf(text) ?? (_short.hasMatch(text) ? _shortMinutes : null),
    language: _languageOf(text),
    like: like?.title,
    person: person?.name,
  );
}

({List<String> genres, List<String> excluded}) _genresOf(String text) {
  final genres = <String>[];
  final excluded = <String>[];
  final starts = <String, int>{};
  for (final entry in _genres.entries) {
    final match = entry.value.words.firstMatch(text);
    if (match == null) continue;
    final before = _word
        .allMatches(text.substring(0, match.start))
        .map((m) => m.group(0)!)
        .toList();
    final near = before.length <= 2
        ? before
        : before.sublist(before.length - 2);
    if (near.any(_negators.contains)) {
      excluded.add(entry.key);
    } else {
      genres.add(entry.key);
      starts[entry.key] = match.start;
    }
  }
  // Order of asking decides which genre is "second".
  genres.sort((a, b) => starts[a]!.compareTo(starts[b]!));
  return (genres: genres, excluded: excluded);
}

int? _maxRuntimeOf(String text) {
  final match = _maxLength.firstMatch(text);
  if (match == null) return null;
  final amount = match[1] != null
      ? double.parse(match[1]!)
      : _hourWords[match[2]]!.toDouble();
  final unit = match[3]!;
  final hours = unit.startsWith('h');
  final extra = hours && match[4] != null ? 30 : 0;
  final minutes = (hours ? amount * 60 : amount).round() + extra;
  return minutes > 0 ? minutes : null;
}

(int?, int?) _yearsOf(String text, int year) {
  int? from;
  int? to;
  final decade = _decade.firstMatch(text);
  if (decade != null) {
    final digit = int.parse(decade[2]!);
    final century = decade[1];
    final start = century != null
        ? int.parse('$century${decade[2]}0')
        : (digit >= 3 ? 1900 + digit * 10 : 2000 + digit * 10);
    from = start;
    to = start + 9;
  }
  final after = _fromYear.firstMatch(text);
  final before = _beforeYear.firstMatch(text);
  if (after != null) from = int.parse(after[1]!);
  if (before != null) to = int.parse(before[1]!) - 1;
  if (from == null && to == null) {
    final plain = _plainYear.firstMatch(text);
    if (plain != null) {
      from = to = int.parse(plain[1]!);
    } else if (_recent.hasMatch(text)) {
      from = year - _recentYears + 1;
    }
  }
  return (from, to);
}

String? _languageOf(String text) {
  String? language;
  for (final word in _word.allMatches(text)) {
    language ??= _languages[word.group(0)];
  }
  return language;
}

/// The liked title (longest phrase; the finder shortens it) and where it sits.
({String title, ({int start, int end}) span})? _likeOf(
  String message, {
  int? personAt,
}) {
  final liked = _like.firstMatch(message);
  if (liked == null) return null;
  final from = liked.start + liked[1]!.length;
  var raw = liked[2]!;
  final cuts = [
    ?_likeYearTail.firstMatch(raw)?.start,
    if (personAt != null && personAt > from && personAt < from + raw.length)
      personAt - from,
  ];
  if (cuts.isNotEmpty) raw = raw.substring(0, cuts.reduce(min));
  var title = raw.trim().replaceAll(_edgeQuotes, '');
  title = title.replaceFirst(_mediaSuffix, '');
  final words = title.toLowerCase().split(' ');
  final first = words.first;
  final second = words.length > 1 ? words[1] : '';
  // Capital "It" ending the phrase is the film; lower case is filler.
  final filmIt = title == 'It';
  final filler =
      (!filmIt && _likeSkip.contains(first)) ||
      (first == 'the' && (words.length == 1 || _likeFiller.contains(second)));
  if (title.isEmpty || filler || _isFilterWords(title)) return null;
  return (title: title, span: (start: from, end: from + raw.length));
}

bool _isFilterWords(String title) {
  final words = _word.allMatches(title.toLowerCase()).map((m) => m.group(0)!);
  return words.isNotEmpty && words.every(_isFilterWord);
}
