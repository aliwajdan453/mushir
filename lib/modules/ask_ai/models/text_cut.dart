final _spaces = RegExp(r'\s+');

/// [text] on one line, cut at a word end within [max] characters, with "..."
/// when something was cut.
String cutAtWord(String text, int max) {
  final line = text.trim().replaceAll(_spaces, ' ');
  if (line.length <= max) return line;
  var end = line.lastIndexOf(' ', max);
  if (end < max ~/ 2) end = max;
  return '${line.substring(0, end).trimRight()}...';
}

final _sentenceEnd = RegExp(r'[.!?](?=\s|$)');

/// [text] cut after the last sentence end within [max] characters, else like
/// [cutAtWord].
String cutAtSentence(String text, int max) {
  final line = text.trim().replaceAll(_spaces, ' ');
  if (line.length <= max) return line;
  var end = -1;
  for (final m in _sentenceEnd.allMatches(line)) {
    if (m.end > max) break;
    end = m.end;
  }
  return end < max ~/ 4 ? cutAtWord(line, max) : line.substring(0, end);
}
