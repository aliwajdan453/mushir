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
final _dash = RegExp(r'^[-–—]\s');
final _extraStars = RegExp(r'^\*{3,}(?=[^*])');
final _listNumber = RegExp(r'^\d{1,2}[.)]\s+');
const _maxTitleChars = 80;
const _maxBareWords = 8;

/// Where the closing [close] of a title starts; extra marks before it belong
/// to the title's own emphasis.
int _closeAt(String body, String open, String close) {
  if (close.length != 2) return body.indexOf(close, open.length);
  final first = RegExp('${RegExp.escape(close[0])}{2,}')
      .allMatches(body, open.length)
      .firstOrNull;
  return first == null ? -1 : first.end - 2;
}

/// [inner] without a list number, quotes or emphasis around the name.
String _bareTitle(String inner) {
  var t = inner.trim().replaceFirst(_listNumber, '');
  for (var again = true; again && t.length > 1;) {
    again = false;
    for (final pair in const ['**', '__', '*', '_', '"', '“”']) {
      final first = pair[0];
      final last = pair[pair.length - 1];
      if (pair.length == 2 && first == last) {
        if (t.startsWith(pair) && t.endsWith(pair) && t.length > 4) {
          t = t.substring(2, t.length - 2).trim();
          again = true;
        }
      } else if (t.startsWith(first) && t.endsWith(last) && t.length > 2) {
        t = t.substring(1, t.length - 1).trim();
        again = true;
      }
    }
  }
  return t;
}

/// The title a line names, or null for anything that is not a title line.
ReplyTitle? parseTitleLine(String line) {
  final marker = _marker.firstMatch(line);
  var body = line.substring(marker?.end ?? 0).trim();
  // Models sometimes write "- - **Title**".
  if (marker != null) {
    for (var again = _marker.firstMatch(body); again != null;) {
      body = body.substring(again.end).trim();
      again = _marker.firstMatch(body);
    }
  }
  // "****Title**" and "**1. Title**" are one bold title.
  body = body.replaceFirst(_extraStars, '**');
  if (body.isEmpty) return null;

  String? title;
  int? year;
  String rest;
  var bold = false;
  final open = _wrappers.keys
      .where(body.startsWith)
      .fold<String?>(null, (a, b) => a == null || b.length > a.length ? b : a);
  if (open != null) {
    final close = _wrappers[open]!;
    final end = _closeAt(body, open, close);
    if (end <= open.length) return null;
    var inner = _bareTitle(body.substring(open.length, end));
    rest = body.substring(end + close.length);
    final inside = _trailYear.firstMatch(inner);
    if (inside != null) {
      inner = inside[1]!.trim();
      year = int.parse(inside[2]!);
    }
    title = inner;
    bold = open == '**' || open == '__';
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
  if (marker == null &&
      year == null &&
      !(bold && reason.isNotEmpty && _dash.hasMatch(tail))) {
    return null;
  }
  return ReplyTitle(
    title: title,
    year: year,
    reason: reason,
    hasMarker: marker != null,
  );
}

final _toolText = RegExp(r'<\/?tool_(?:code|call)', caseSensitive: false);

/// [reply] up to where the model starts to repeat its function list.
String withoutToolText(String reply) {
  final at = _toolText.firstMatch(reply)?.start;
  return at == null ? reply : reply.substring(0, at).trimRight();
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
  if (names.isEmpty) return withoutToolText(reply);
  final list = names.length == 1
      ? names.single
      : '${names.take(names.length - 1).join(', ')} and ${names.last}';
  return 'I suggested $list.';
}
