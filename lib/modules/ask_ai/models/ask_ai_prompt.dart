import 'search_result.dart';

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
  'one': 1,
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
  'show',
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
  'comedy',
  'comedies',
  'drama',
  'dramas',
  'thriller',
  'thrillers',
  'documentary',
  'documentaries',
  'western',
  'westerns',
  'cartoon',
  'cartoons',
  'romcom',
  'romcoms',
};
// "which one", "another one", "the first one": a reference, not a count.
const _oneBefore = {
  'which', 'another', 'the', 'that', 'this', 'each', 'every', 'any', 'no', //
  'of', 'like', 'first', 'second', 'last', 'next', 'same', 'other',
};
const _oneAfter = {'of', 'you', 'i', 'that', 'more', 'in', 'from', 'is', 'was'};
final _movieNouns = RegExp(
  r'\b(?:rom-?coms?|romantic comed(?:y|ies)|thrillers?|slashers?|biopics?|blockbusters?)\b',
);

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
  if (!movie && !show && _movieNouns.hasMatch(message.toLowerCase())) {
    return AskKind.movie;
  }
  if (movie == show) return AskKind.any;
  return movie ? AskKind.movie : AskKind.tv;
}

int? _numberOf(String word) {
  final digits = int.tryParse(word);
  if (digits == null) return _numberWords[word];
  return word.length <= 2 && digits >= 1 ? digits : null;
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
    if (number == 1 && words[i] == 'one') {
      final before = i == 0 ? '' : words[i - 1];
      final after = i + 1 < words.length ? words[i + 1] : '';
      if (_oneBefore.contains(before) || _oneAfter.contains(after)) continue;
    }
    final end = i + 4 < words.length ? i + 4 : words.length;
    if (words.sublist(i + 1, end).any(_countedNouns.contains)) return number;
  }
  return null;
}

const askAiInstruction =
    'You are a movie and TV assistant connected to the user\'s catalog. '
    'Asking for something to watch IS a request for an action: call '
    'search_catalog. Asking about one title IS a request for an action: call '
    'get_title_details. Never name titles from memory. Only greetings and '
    'small talk get a normal answer. Keep in mind what the user said earlier '
    'in the chat. If a title is not in the catalog, say so.';

const _maxSuggestions = 10;
final _singular = RegExp(r'\b(?:another|one more|a different)\b');

/// How many titles a suggestion request gets: the asked number, else 1 for
/// "another one", 3 when the kind is open, otherwise 5.
int askSuggestionCount(String request, String kind) {
  final asked = askCountOf(request);
  if (asked != null) return asked.clamp(1, _maxSuggestions);
  if (_singular.hasMatch(request.toLowerCase())) return 1;
  return kind == AskKind.any ? 3 : 5;
}

/// How many titles a suggestion gets: the number the user typed, 1 for
/// "another one", else [modelCount] (1 to 10), else [askSuggestionCount].
int resolvedSuggestionCount(String request, String kind, {int? modelCount}) {
  final base = askSuggestionCount(request, kind);
  final fixed =
      askCountOf(request) != null || _singular.hasMatch(request.toLowerCase());
  return fixed ? base : modelCount?.clamp(1, _maxSuggestions) ?? base;
}

/// The sentence that tells the model how many titles to name.
String askAiPickLine(int count) {
  final pick = count == 1 ? 'the 1 title' : 'the $count titles';
  final fits = count == 1 ? 'fits' : 'fit';
  return 'Answer with $pick from this list that $fits the user best, one per '
      'line, each shortened to one sentence.';
}

const _maxMessageChars = 6000;

/// What the model receives for [request]; the user only sees [request].
/// A suggestion request carries the [found] titles the model must choose from,
/// after what the user already loved.
String buildAskAiMessage(
  String request, {
  required String kind,
  required bool suggestion,
  SearchResult? found,
}) {
  if (!suggestion) return request;
  if (found == null || found.lines.isEmpty) {
    final count = askSuggestionCount(request, kind);
    final noun = switch (kind) {
      AskKind.movie => count == 1 ? 'movie' : 'movies',
      AskKind.tv => count == 1 ? 'TV show' : 'TV shows',
      _ => 'movies or TV shows',
    };
    return '$request\n\nSuggest $count $noun, one per line like '
        '**Title** (year) - one sentence about it. Only real, well-known titles.';
  }
  final extra = [
    ?found.profile,
    if (found.liked.isNotEmpty)
      'The user already loved these, do not suggest them: ${found.liked.join(', ')}.',
    for (final r in found.reviews)
      'The user wrote about ${r['title']}: ${r['text']}',
    ...found.notes,
  ];
  final more = extra.isEmpty ? '' : '${extra.join('\n')}\n\n';
  String message(List<String> lines) =>
      '$request\n\n$more'
      'Choose only from this list:\n${lines.map((l) => '- $l').join('\n')}'
      '\n\n${askAiPickLine(found.pick)}';
  var lines = found.lines;
  while (lines.length > 1 && message(lines).length > _maxMessageChars) {
    lines = lines.sublist(0, lines.length - 1);
  }
  return message(lines);
}
