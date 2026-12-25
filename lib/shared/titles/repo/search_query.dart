/// Free text to a safe FTS5 MATCH expression, or null if nothing searchable.
String? ftsMatch(String input) {
  final tokens = _tokens(input);
  if (tokens.isEmpty) return null;
  return tokens
      .map((t) => '"${t.length > 40 ? t.substring(0, 40) : t}"*')
      .join(' ');
}

List<String> _tokens(String input) => RegExp(
  r'[\p{L}\p{N}]+',
  unicode: true,
).allMatches(input).map((m) => m.group(0)!).take(8).toList();

/// The char when the search is one letter or digit; FTS has no 1-char prefix.
String? singleCharSearch(String input) {
  final tokens = _tokens(input);
  return tokens.length == 1 && tokens.first.runes.length == 1
      ? tokens.first
      : null;
}

String likeEscape(String input) =>
    input.replaceAll(r'\', r'\\').replaceAll('%', r'\%').replaceAll('_', r'\_');
