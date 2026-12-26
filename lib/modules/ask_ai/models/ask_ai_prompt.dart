import 'title_ref.dart';

abstract final class AskKind {
  static const movie = 'movie';
  static const tv = 'tv';
  static const any = 'any';
}

final _words = RegExp('[a-z0-9]+');

const _movieWords = {'movie', 'movies', 'film', 'films', 'flick', 'flicks'};
const _showWords = {
  'shows',
  'series',
  'tv',
  'television',
  'sitcom',
  'sitcoms',
  'miniseries',
};
const _verbBefore = {
  'please',
  'pls',
  'you',
  'to',
  'and',
  'then',
  'just',
  'can',
  'could',
  'would',
  'will',
  'let',
  'now',
};
const _verbAfter = {'me', 'us', 'them', 'him', 'her', 'you', 'my'};
const _numberWords = {
  'two': 2,
  'three': 3,
  'four': 4,
  'five': 5,
  'six': 6,
  'seven': 7,
  'eight': 8,
  'nine': 9,
  'ten': 10,
};
const _countedNouns = {
  ..._movieWords,
  ..._showWords,
  'title',
  'titles',
  'pick',
  'picks',
  'suggestion',
  'suggestions',
  'recommendation',
  'recommendations',
  'option',
  'options',
  'idea',
  'ideas',
};

/// 'movie', 'tv', or 'any' when neither or both are named.
String askKindOf(String message) {
  final words = _words
      .allMatches(message.toLowerCase())
      .map((m) => m.group(0)!)
      .toList();
  var movie = false;
  var show = false;
  for (var i = 0; i < words.length; i++) {
    final word = words[i];
    if (_movieWords.contains(word)) movie = true;
    if (_showWords.contains(word)) show = true;
    if (word == 'show') {
      final before = i == 0 ? null : words[i - 1];
      final after = i + 1 < words.length ? words[i + 1] : null;
      final verb =
          before == null ||
          _verbBefore.contains(before) ||
          (after != null &&
              (_verbAfter.contains(after) || int.tryParse(after) != null));
      if (!verb) show = true;
    }
  }
  if (movie == show) return AskKind.any;
  return movie ? AskKind.movie : AskKind.tv;
}

int? _numberOf(String word) {
  final digits = int.tryParse(word);
  if (digits == null) return _numberWords[word];
  return word.length <= 2 && digits >= 2 ? digits : null;
}

/// How many suggestions the message asks for, or null when it names no number.
int? askCountOf(String message) {
  final words = _words
      .allMatches(message.toLowerCase())
      .map((m) => m.group(0)!)
      .toList();
  for (var i = 0; i < words.length; i++) {
    final number = _numberOf(words[i]);
    if (number == null) continue;
    final end = i + 4 < words.length ? i + 4 : words.length;
    if (words.sublist(i + 1, end).any(_countedNouns.contains)) return number;
  }
  return null;
}

const askAiInstruction =
    'You are a friendly movie and TV expert chatting with the user. '
    'Answer the question they ask, in a few short sentences. '
    'Only list titles when they ask for suggestions.';

final _singular = RegExp(r'\b(?:another|one more|a different)\b');

/// How many titles a suggestion request gets: the asked number, else 1 for
/// "another one", 3 when the kind is open, otherwise 5.
int askSuggestionCount(String request, String kind) {
  final asked = askCountOf(request);
  if (asked != null) return asked;
  if (_singular.hasMatch(request.toLowerCase())) return 1;
  return kind == AskKind.any ? 3 : 5;
}

/// What the model receives for [request]; the user only sees [request].
/// A suggestion request carries the [candidates] the model must choose from.
String buildAskAiMessage(
  String request, {
  required String kind,
  required bool suggestion,
  List<TitleRef> candidates = const [],
}) {
  if (!suggestion) return request;
  final count = askSuggestionCount(request, kind);
  const format =
      'Write one per line, like this: - **Title** (year) - one short reason '
      'to watch it, about its story or mood.';
  if (candidates.isEmpty) {
    final noun = switch (kind) {
      AskKind.movie => count == 1 ? 'movie' : 'movies',
      AskKind.tv => count == 1 ? 'TV show' : 'TV shows',
      _ => 'movies or TV shows',
    };
    return '$request\n\nSuggest $count $noun. $format '
        'Only real, well-known titles.';
  }
  final list = candidates.map((c) => '- ${c.line}').join('\n');
  final pick = count == 1
      ? '1 title from the list'
      : '$count different titles from the list';
  return '$request\n\nChoose only from this list:\n$list\n\nPick $pick. $format';
}
