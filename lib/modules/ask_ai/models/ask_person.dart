/// A person named in a request: the name as written, and where it sits.
typedef AskPerson = ({String name, int start, int end});

const _stop = {
  'and', 'but', 'or', 'from', 'in', 'that', 'who', 'which', 'with', 'for',
  'about', 'after', 'before', 'under', 'over', 'to', 'of', 'please', 'like',
  'as', 'on', 'at', 'since', 'where', 'when', 'is', 'are', 'was', 'not', //
  'no', 'without', 'the', 'a', 'an', 'my', 'me', 'us', 'you',
};
const _particles = {
  'de', 'van', 'von', 'da', 'di', 'del', 'la', 'le', 'bin', 'al', 'el', 'du', //
  'der', 'den', 'ter',
};
const _leadIn = {
  'suggest', 'recommend', 'show', 'give', 'find', 'name', 'list', 'any', //
  'some', 'the', 'a', 'an', 'all', 'more', 'other', 'good', 'great', 'me',
  'please', 'i', 'want', 'need', 'watch', 'see', 'what', 'which', 'got',
};
const _superlatives = {
  'best', 'top', 'greatest', 'favourite', 'favorite', 'classic', 'popular', //
  'underrated', 'finest', 'latest', 'new',
};

final _cue = RegExp(
  r'\b(starring|featuring|directed by|with|by)\s+',
  caseSensitive: false,
);
final _nameWord = RegExp(r"^\p{L}[\p{L}\p{N}'.\-]*$", unicode: true);
final _kindNoun = RegExp(
  r'^(?:movies?|films?|shows?|series|tv|flicks?)$',
  caseSensitive: false,
);
final _beforeKind = RegExp(
  r"((?:\p{Lu}[\p{L}'.\-]*)(?:\s+(?:(?:de|van|von|da|di|del|la|le|bin|al|el|du)\s+)?\p{Lu}[\p{L}'.\-]*)*)\s+(?:movies?|films?|shows?|series)\b",
  unicode: true,
);
final _wordsBefore = RegExp(r'[A-Za-z]+');
final _whitespace = RegExp(r'\s+');
final _wrapAround = RegExp(r'^[("“]+|[,.;:!?)"”]+$');
final _wordEnd = RegExp(r'[,;:!?)]$');

bool _isUpper(String word) => word[0] != word[0].toLowerCase();

List<String> _nameWords(
  String rest,
  bool Function(String) isFilterWord, {
  required bool capitalised,
}) {
  final words = <String>[];
  for (final raw in rest.split(_whitespace)) {
    final word = raw.replaceAll(_wrapAround, '');
    if (word.isEmpty || !_nameWord.hasMatch(word)) break;
    final lower = word.toLowerCase();
    final particle = words.isNotEmpty && _particles.contains(lower);
    if (!particle &&
        (_stop.contains(lower) ||
            _kindNoun.hasMatch(word) ||
            isFilterWord(lower))) {
      break;
    }
    if (capitalised && !particle && !_isUpper(word)) break;
    words.add(word);
    if (words.length >= 4 || _wordEnd.hasMatch(raw)) break;
  }
  while (words.isNotEmpty && _particles.contains(words.last.toLowerCase())) {
    words.removeLast();
  }
  return words;
}

/// The cast or director a request names, or null. "with X", "by X" and
/// "X movies" need capitals; [isFilterWord] words are never part of a name.
AskPerson? personIn(String message, bool Function(String) isFilterWord) {
  for (final cue in _cue.allMatches(message)) {
    final strong = cue[1]!.toLowerCase();
    final plain = strong == 'with' || strong == 'by';
    final rest = message.substring(cue.end);
    final words = _nameWords(rest, isFilterWord, capitalised: plain);
    if (words.isEmpty || (plain && words.length < 2)) continue;
    final name = words.join(' ');
    final at = message.indexOf(words.first, cue.end);
    return (name: name, start: cue.start, end: at + name.length);
  }
  for (final named in _beforeKind.allMatches(message)) {
    final words = named[1]!.split(_whitespace);
    final before = _wordsBefore
        .allMatches(message.substring(0, named.start))
        .map((m) => m.group(0)!.toLowerCase())
        .toList();
    var superlative = before.isNotEmpty && _superlatives.contains(before.last);
    var from = 0;
    while (from < words.length - 1 || (from < words.length && !superlative)) {
      final lower = words[from].toLowerCase();
      if (!_leadIn.contains(lower) && !_superlatives.contains(lower)) break;
      if (_superlatives.contains(lower)) superlative = true;
      from++;
    }
    final name = words.sublist(from);
    if (name.isEmpty || name.any((w) => isFilterWord(w.toLowerCase()))) {
      continue;
    }
    if (name.length < 2 && !superlative) continue;
    final text = name.join(' ');
    final at = message.indexOf(name.first, named.start);
    return (name: text, start: at, end: at + text.length);
  }
  return null;
}
