/// One-line plain preview of the first non-empty line of [text].
String markdownToPlainText(String text) {
  for (final raw in text.split('\n')) {
    final line = raw.trim();
    if (line.isEmpty || _skippedLine.hasMatch(line)) continue;
    var s = line.replaceFirst(_lineLead, '');
    s = s.replaceAllMapped(_image, (m) => m[1]!);
    s = s.replaceAllMapped(_link, (m) => m[1]!);
    s = s.replaceAllMapped(_code, (m) => m[1]!);
    s = s.replaceAllMapped(_bold, (m) => m[1] ?? m[2]!);
    s = s.replaceAllMapped(_strike, (m) => m[1]!);
    s = s.replaceAllMapped(_italic, (m) => m[1] ?? m[2]!);
    s = s.replaceAll(_spaces, ' ').trim();
    if (s.isNotEmpty) return s;
  }
  return '';
}

final _skippedLine = RegExp(r'^(```|~~~|([-*_]\s*){3,}$|\|?\s*:?-+:?\s*\|)');
final _lineLead = RegExp(
  r'^(?:>+\s*)*(?:#{1,6}\s+|(?:[-*+]|\d+[.)])\s+(?:\[[ xX]\]\s+)?)?',
);
final _image = RegExp(r'!\[([^\[\]]*)\]\([^)]*\)');
final _link = RegExp(r'\[([^\[\]]+)\]\([^)]*\)');
final _code = RegExp(r'`+([^`]+)`+');
final _bold = RegExp(
  r'(?<![\w*])\*\*(?=\S)(.+?)(?<=\S)\*\*(?![\w*])|(?<!\w)__(?=\S)(.+?)(?<=\S)__(?!\w)',
);
final _strike = RegExp(r'~~(?=\S)(.+?)(?<=\S)~~');
final _italic = RegExp(
  r'(?<![\w*])\*(?=[^\s*])(.+?)(?<=[^\s*])\*(?![\w*])|(?<!\w)_(?=[^\s_])(.+?)(?<=[^\s_])_(?!\w)',
);
final _spaces = RegExp(r'\s+');

/// Replaces images with their alt text so nothing can be fetched.
String markdownWithoutImages(String text) {
  if (!text.contains('![')) return text;
  final out = StringBuffer();
  var inFence = false;
  for (final line in text.split('\n')) {
    if (out.isNotEmpty) out.write('\n');
    if (_fenceLine.hasMatch(line)) inFence = !inFence;
    out.write(inFence ? line : _withoutImagesInLine(line));
  }
  return out.toString();
}

final _fenceLine = RegExp(r'^\s{0,3}(```|~~~)');
final _imageAnywhere = RegExp(
  r'!\[([^\[\]\n]*)\]\((?:[^()\s]|\([^()\s]*\))*(?:\s+"[^"\n]*")?\)',
);

String _withoutImagesInLine(String line) {
  if (!line.contains('![')) return line;
  final out = StringBuffer();
  var i = 0;
  while (i < line.length) {
    if (line.codeUnitAt(i) == 0x60) {
      var run = 1;
      while (i + run < line.length && line.codeUnitAt(i + run) == 0x60) {
        run++;
      }
      final ticks = '`' * run;
      final close = line.indexOf(ticks, i + run);
      final end = close == -1 ? i + run : close + run;
      out.write(line.substring(i, end));
      i = end;
      continue;
    }
    final next = line.indexOf('`', i);
    final stop = next == -1 ? line.length : next;
    out.write(
      line.substring(i, stop).replaceAllMapped(_imageAnywhere, (m) => m[1]!),
    );
    i = stop;
  }
  return out.toString();
}

/// Text safe to render while a reply is still arriving: an unfinished mark,
/// link, table or code fence is held back or closed so no raw symbol shows.
String markdownForStreaming(String text) {
  final fence = _openFence(text);
  if (fence != null) return _closeFence(text, fence);

  var lines = text.split('\n');
  lines = _dropUnfinishedTable(lines);
  var result = lines.join('\n');
  final start = _paragraphStart(result);
  final hold = _firstOpenMark(result.substring(start));
  if (hold != null) result = result.substring(0, start + hold);
  result = result.trimRight();
  return _dropBareMarker(result);
}

class _Fence {
  const _Fence(this.mark, this.length, this.lineStart);
  final String mark;
  final int length;
  final int lineStart;
}

final _fenceOpen = RegExp(r'^\s{0,3}(`{3,}|~{3,})');

_Fence? _openFence(String text) {
  _Fence? open;
  var offset = 0;
  for (final line in text.split('\n')) {
    final m = _fenceOpen.firstMatch(line);
    if (m != null) {
      final run = m[1]!;
      if (open == null) {
        open = _Fence(run[0], run.length, offset);
      } else if (run[0] == open.mark &&
          run.length >= open.length &&
          line.trim() == run) {
        open = null;
      }
    }
    offset += line.length + 1;
  }
  return open;
}

String _closeFence(String text, _Fence fence) {
  var body = text;
  final lastBreak = body.lastIndexOf('\n');
  final tail = body.substring(lastBreak + 1);
  final isOpeningLine = lastBreak + 1 == fence.lineStart;
  final partialClose =
      !isOpeningLine &&
      tail.isNotEmpty &&
      tail.trim().split('').every((c) => c == fence.mark);
  if (partialClose) body = body.substring(0, lastBreak + 1);
  if (!body.endsWith('\n')) body += '\n';
  return '$body${fence.mark * fence.length}';
}

final _tableLine = RegExp(r'^\s*\|');
final _tableRule = RegExp(r'^\s*\|?\s*:?-+:?\s*(\|\s*:?-+:?\s*)*\|?\s*$');

List<String> _dropUnfinishedTable(List<String> lines) {
  var first = lines.length;
  while (first > 0 && _tableLine.hasMatch(lines[first - 1])) {
    first--;
  }
  if (first == lines.length) return lines;
  final run = lines.sublist(first);
  if (run.length < 2 || !_tableRule.hasMatch(run[1])) {
    return lines.sublist(0, first);
  }
  final last = run.last.trimRight();
  if (run.length > 2 &&
      (!last.endsWith('|') || _cells(last) != _cells(run[0]))) {
    return lines.sublist(0, lines.length - 1);
  }
  return lines;
}

final _leadingPipe = RegExp(r'^\|');
final _trailingPipe = RegExp(r'\|$');

int _cells(String row) => row
    .trim()
    .replaceFirst(_leadingPipe, '')
    .replaceFirst(_trailingPipe, '')
    .split('|')
    .length;

int _paragraphStart(String text) {
  final i = text.lastIndexOf('\n\n');
  return i == -1 ? 0 : i + 2;
}

const _holdLeash = 160;

int? _firstOpenMark(String p) {
  final open = <({String ch, int len, int at})>[];
  int? hold;
  void note(int at) {
    if (p.length - at > _holdLeash) return;
    if (hold == null || at < hold!) hold = at;
  }

  var i = 0;
  var lineStart = true;
  while (i < p.length) {
    final c = p[i];
    if (c == '\n') {
      lineStart = true;
      i++;
      continue;
    }
    if (lineStart && c == ' ') {
      i++;
      continue;
    }
    if (lineStart) {
      lineStart = false;
      if ((c == '*' || c == '-' || c == '+') &&
          (i + 1 >= p.length || p[i + 1] == ' ')) {
        i++;
        continue;
      }
    }
    if (c == r'\') {
      i += 2;
      continue;
    }
    if (c == '`') {
      var run = 1;
      while (i + run < p.length && p[i + run] == '`') {
        run++;
      }
      final close = _closingTicks(p, i + run, run);
      if (close == -1) {
        note(i);
        break;
      }
      i = close + run;
      continue;
    }
    if (c == '*' || c == '_' || c == '~') {
      var run = 1;
      while (i + run < p.length && p[i + run] == c) {
        run++;
      }
      final before = i == 0 ? '' : p[i - 1];
      final after = i + run >= p.length ? '' : p[i + run];
      final intraword = c == '_' && _isWord(before) && _isWord(after);
      if (!intraword && !(c == '~' && run < 2)) {
        final canClose = before.isNotEmpty && !_isSpace(before);
        final canOpen = after.isNotEmpty && !_isSpace(after);
        var left = run;
        while (left > 0) {
          final unit = left >= 2 ? 2 : 1;
          left -= unit;
          final at = open.lastIndexWhere((o) => o.ch == c && o.len == unit);
          if (at != -1 && canClose) {
            open.removeAt(at);
          } else if (canOpen) {
            open.add((ch: c, len: unit, at: i));
          } else if (after.isEmpty) {
            note(i);
          }
        }
      }
      i += run;
      continue;
    }
    if (c == '[' || (c == '!' && i + 1 < p.length && p[i + 1] == '[')) {
      final from = i;
      final bracket = c == '[' ? i : i + 1;
      final close = p.indexOf(']', bracket + 1);
      final newline = p.indexOf('\n', bracket + 1);
      final sameLine = newline == -1 || (close != -1 && close < newline);
      if (close == -1 || !sameLine) {
        if (newline == -1) note(from);
      } else if (close + 1 < p.length &&
          p[close + 1] == '(' &&
          p.indexOf(')', close + 2) == -1) {
        note(from);
      }
      i = bracket + 1;
      continue;
    }
    i++;
  }
  for (final o in open) {
    note(o.at);
  }
  return hold;
}

int _closingTicks(String p, int from, int run) {
  var i = from;
  while (i < p.length) {
    if (p[i] == '`') {
      var n = 1;
      while (i + n < p.length && p[i + n] == '`') {
        n++;
      }
      if (n == run) return i;
      i += n;
    } else {
      i++;
    }
  }
  return -1;
}

bool _isSpace(String c) => c == ' ' || c == '\n' || c == '\t';

final _wordChar = RegExp(r'[\p{L}\p{N}]', unicode: true);

bool _isWord(String c) => c.isNotEmpty && _wordChar.hasMatch(c);

final _bareMarker = RegExp(r'(^|\n)[ \t]*(?:[-*+]|\d+[.)]|#{1,6}|>+)$');

String _dropBareMarker(String text) {
  final m = _bareMarker.firstMatch(text);
  if (m == null) return text;
  return text.substring(0, m.start).trimRight();
}
