import '../../../shared/titles/models/title_match.dart';
import 'markdown_text.dart';

/// A title the reply names on one line, with the model's own words about it.
class ReplyTitle {
  const ReplyTitle({
    required this.title,
    required this.reason,
    this.year,
    this.hasMarker = false,
  });

  final String title;
  final int? year;
  final String reason;

  /// The line is a list item, so an unknown title is worth a note.
  final bool hasMarker;

  /// Same title and year, so the same catalog lookup.
  String get key => '${normalizeTitle(title)}|${year ?? ''}';
}

sealed class ReplyPart {
  const ReplyPart();
}

/// Markdown lines kept as they were written.
class ReplyText extends ReplyPart {
  const ReplyText(this.text);

  final String text;
}

/// One complete line that reads as a title; [raw] is the line to fall back to.
class ReplyEntry extends ReplyPart {
  const ReplyEntry(this.raw, this.title);

  final String raw;
  final ReplyTitle title;
}

/// Splits a reply into text and title lines. The unfinished last line stays
/// text unless [complete]. Fenced code and prose are never read as titles.
List<ReplyPart> splitReply(String text, {bool complete = true}) {
  final lines = text.split('\n');
  final parts = <ReplyPart>[];
  final run = <String>[];
  void flush() {
    final text = run.join('\n');
    run.clear();
    if (text.trim().isNotEmpty) parts.add(ReplyText(text));
  }

  var inFence = false;
  for (var i = 0; i < lines.length; i++) {
    final line = lines[i];
    if (_fence.hasMatch(line)) inFence = !inFence;
    final finished = complete || i < lines.length - 1;
    final title = inFence || !finished ? null : parseTitleLine(line);
    if (title == null) {
      run.add(line);
    } else {
      flush();
      parts.add(ReplyEntry(line, title));
    }
  }
  flush();
  return parts;
}

final _fence = RegExp(r'^\s{0,3}(```|~~~)');
final _marker = RegExp(r'^\s{0,3}(?:[-*•]|\d{1,2}[.)])\s+');
const _yearText = r'(?:18|19|20)\d\d';
final _bareYear = RegExp(r'^(.+?)\s*[(\[](' + _yearText + r')[)\]](.*)$');
final _trailYear = RegExp(r'^(.+?)\s*[(\[](' + _yearText + r')[)\]]$');
final _afterYear = RegExp(
  r'^\s*(?:[(\[](' + _yearText + r')[)\]]|[:,]\s*(' + _yearText + r')\b)',
);
final _whitespace = RegExp(r'\s+');
final _titleStart = RegExp(r'^[\p{Lu}\p{N}]', unicode: true);
final _separator = RegExp(r'^(?:[-–—]\s+|[–—:]\s*)');
const _wrappers = {
  '**': '**',
  '__': '__',
  '*': '*',
  '_': '_',
  '"': '"',
  '“': '”',
  '[': ']',
};
const _maxTitleChars = 80;
const _maxBareWords = 8;

/// The title a line names, or null for anything that is not a title line.
ReplyTitle? parseTitleLine(String line) {
  final marker = _marker.firstMatch(line);
  final body = line.substring(marker?.end ?? 0).trim();
  if (body.isEmpty) return null;

  String? title;
  int? year;
  String rest;
  final open = _wrappers.keys
      .where(body.startsWith)
      .fold<String?>(null, (a, b) => a == null || b.length > a.length ? b : a);
  if (open != null) {
    final close = _wrappers[open]!;
    final end = body.indexOf(close, open.length);
    if (end <= open.length) return null;
    var inner = body.substring(open.length, end).trim();
    rest = body.substring(end + close.length);
    final inside = _trailYear.firstMatch(inner);
    if (inside != null) {
      inner = inside[1]!.trim();
      year = int.parse(inside[2]!);
    }
    title = inner;
  } else {
    if (marker == null) return null;
    final match = _bareYear.firstMatch(body);
    if (match == null) return null;
    title = match[1]!.trim();
    year = int.parse(match[2]!);
    rest = match[3]!;
    if (title.split(_whitespace).length > _maxBareWords ||
        title.contains('*') ||
        !_titleStart.hasMatch(title)) {
      return null;
    }
  }
  if (title.isEmpty || title.length > _maxTitleChars) return null;

  if (year == null) {
    final after = _afterYear.firstMatch(rest);
    if (after != null) {
      year = int.parse((after[1] ?? after[2])!);
      rest = rest.substring(after.end);
    }
  }
  final tail = rest.trim();
  var reason = '';
  if (tail.isNotEmpty) {
    final sep = _separator.firstMatch(tail);
    if (sep == null) return null;
    reason = markdownToPlainText(tail.substring(sep.end));
  }
  if (marker == null && year == null) return null;
  return ReplyTitle(
    title: title,
    year: year,
    reason: reason,
    hasMarker: marker != null,
  );
}

/// One plain sentence naming the titles of a suggestion [reply] in order,
/// without reasons, for the chat history. The reply itself when no line
/// names a title.
String suggestionSummary(String reply) {
  final names = <String>[];
  for (final part in splitReply(reply)) {
    if (part is! ReplyEntry) continue;
    final title = part.title;
    names.add(
      title.year == null ? title.title : '${title.title} (${title.year})',
    );
  }
  if (names.isEmpty) return reply;
  final list = names.length == 1
      ? names.single
      : '${names.take(names.length - 1).join(', ')} and ${names.last}';
  return 'I suggested $list.';
}
