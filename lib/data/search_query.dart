/// Turns free user text into a safe FTS5 MATCH expression, or null when the
/// text holds nothing searchable (empty, only symbols or emoji).
///
/// Only letters and digits survive, each token is quoted and prefix-matched,
/// so FTS operators and quotes in user input can never reach the parser.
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

/// The character when the search is just one letter or digit. FTS has no
/// prefix index for one character and would scan every term, so the caller
/// uses a cheap title-prefix match instead.
String? singleCharSearch(String input) {
  final tokens = _tokens(input);
  return tokens.length == 1 && tokens.first.runes.length == 1
      ? tokens.first
      : null;
}

/// Escapes `%`, `_` and `\` for a LIKE ... ESCAPE '\' pattern.
String likeEscape(String input) =>
    input.replaceAll(r'\', r'\\').replaceAll('%', r'\%').replaceAll('_', r'\_');
