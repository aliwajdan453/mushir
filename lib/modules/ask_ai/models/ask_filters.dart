import '../../../shared/titles/models/suggestion_query.dart';
import 'ask_ai_prompt.dart';

/// Genre words and the TMDB ids they mean for movies and for shows. A kind
/// with no genre for a word is not filtered by it.
final _genres = <String, ({RegExp words, List<int> movie, List<int> tv})>{
  'comedy': (
    words: _w(r'funny|comed(?:y|ies)|hilarious|laugh\w*|sitcoms?'),
    movie: [35],
    tv: [35],
  ),
  'horror': (
    words: _w(r'scary|horror|creepy|spooky|frightening|terrifying'),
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
  'drama': (words: _w(r'dramas?|dramatic'), movie: [18], tv: [18]),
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
final _like = RegExp(
  r'\b(?:like|similar to|reminds? me of)\s+(.+?)(?:\s*[?.!,;]|\s+(?:but|with|and|that|which|from|in|set|for)\b|$)',
);
const _likeSkip = {'a', 'an', 'the', 'this', 'that', 'it', 'some', 'any'};
final _edgeQuotes = RegExp(r'^["“*_]+|["”*_]+$');
final _mediaSuffix = RegExp(
  r'\s+(?:movies?|films?|shows?|series)$',
  caseSensitive: false,
);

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

  static const none = AskFilters();

  bool get isEmpty =>
      genres.isEmpty &&
      excluded.isEmpty &&
      yearFrom == null &&
      yearTo == null &&
      maxRuntime == null &&
      language == null &&
      like == null;

  /// The same filters with one more softer rule dropped, or null when only
  /// the kind and the excluded genres are left. Steps: length, year,
  /// language, second genre.
  AskFilters? relaxed() {
    if (maxRuntime != null) return _copy(maxRuntime: null);
    if (yearFrom != null || yearTo != null) {
      return _copy(yearFrom: null, yearTo: null);
    }
    if (language != null) return _copy(language: null);
    if (genres.length > 1) return _copy(genres: genres.take(1).toList());
    return null;
  }

  AskFilters _copy({
    List<String>? genres,
    Object? yearFrom = _keep,
    Object? yearTo = _keep,
    Object? maxRuntime = _keep,
    Object? language = _keep,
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
      relatedTo: relatedTo,
      exclude: exclude,
    );
  }
}

const _keep = Object();

/// Reads genre, era, length, language and "like X" from [message]. [now] only
/// matters for "new" and "recent".
AskFilters parseAskFilters(String message, {DateTime? now}) {
  final text = message.toLowerCase();
  final genres = _genresOf(text);
  final years = _yearsOf(text, (now ?? DateTime.now()).year);
  return AskFilters(
    genres: genres.genres,
    excluded: genres.excluded,
    yearFrom: years.$1,
    yearTo: years.$2,
    maxRuntime: _short.hasMatch(text) ? _shortMinutes : null,
    language: _languageOf(text),
    like: _likeOf(message),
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

String? _likeOf(String message) {
  final liked = _like.firstMatch(message);
  if (liked == null) return null;
  var title = liked[1]!.trim().replaceAll(_edgeQuotes, '');
  title = title.replaceFirst(_mediaSuffix, '');
  final first = title.split(" ").first;
  return title.isNotEmpty && !_likeSkip.contains(first) ? title : null;
}
