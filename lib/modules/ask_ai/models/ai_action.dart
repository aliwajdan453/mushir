import 'dart:convert';

import 'package:flutter/foundation.dart';

enum AiActionOutcome { running, done, empty, failed }

/// One thing the model did during a turn, saved as JSON with the turn.
@immutable
class AiAction {
  const AiAction({
    required this.type,
    this.args = const {},
    this.relaxed = const [],
    this.count,
    this.titles = const [],
    this.outcome = AiActionOutcome.running,
    this.byApp = false,
    this.note,
    this.durationMs,
  });

  factory AiAction.fromJson(Map<String, Object?> json) {
    final args = json['args'];
    final outcome = json['outcome'];
    return AiAction(
      type: json['type'] is String ? json['type']! as String : 'unknown',
      args: args is Map ? args.map((k, v) => MapEntry('$k', v)) : const {},
      relaxed: _strings(json['relaxed']),
      count: json['count'] is int ? json['count'] as int : null,
      titles: _strings(json['titles']),
      outcome:
          AiActionOutcome.values.asNameMap()[outcome] ?? AiActionOutcome.failed,
      byApp: json['byApp'] == true,
      note: json['note'] is String ? json['note'] as String : null,
      durationMs: json['durationMs'] is int ? json['durationMs'] as int : null,
    );
  }

  static const searchType = 'search';
  static const detailsType = 'details';

  /// The model called the search but sent no filter; the app added them.
  static const noFiltersNote = 'Model searched without filters';

  /// The model did not search at all, so the app did.
  static const fallbackNote = 'Model did not search';

  final String type;
  final Map<String, Object?> args;
  final List<String> relaxed;
  final int? count;
  final List<String> titles;
  final AiActionOutcome outcome;
  final bool byApp;
  final String? note;
  final int? durationMs;

  static List<String> _strings(Object? v) => v is List
      ? [
          for (final e in v)
            if (e is String) e,
        ]
      : const [];

  Map<String, Object?> toJson() => {
    'type': type,
    'args': args,
    'relaxed': relaxed,
    'count': count,
    'titles': titles,
    'outcome': outcome.name,
    'byApp': byApp,
    'note': note,
    'durationMs': durationMs,
  };

  /// Bad input gives an empty list, a bad entry is skipped; never throws.
  static List<AiAction> decode(String? json) {
    if (json == null || json.isEmpty) return const [];
    try {
      final data = jsonDecode(json);
      if (data is! List) return const [];
      final out = <AiAction>[];
      for (final e in data) {
        if (e is! Map) continue;
        try {
          out.add(AiAction.fromJson(e.map((k, v) => MapEntry('$k', v))));
        } on Object {
          continue;
        }
      }
      return out;
    } on Object {
      return const [];
    }
  }

  static String? encode(List<AiAction> actions) => actions.isEmpty
      ? null
      : jsonEncode([for (final a in actions) a.toJson()]);

  AiAction copyWith({
    String? type,
    Map<String, Object?>? args,
    List<String>? relaxed,
    int? count,
    List<String>? titles,
    AiActionOutcome? outcome,
    bool? byApp,
    String? note,
    int? durationMs,
  }) => AiAction(
    type: type ?? this.type,
    args: args ?? this.args,
    relaxed: relaxed ?? this.relaxed,
    count: count ?? this.count,
    titles: titles ?? this.titles,
    outcome: outcome ?? this.outcome,
    byApp: byApp ?? this.byApp,
    note: note ?? this.note,
    durationMs: durationMs ?? this.durationMs,
  );

  /// The one-line collapsed text.
  String get label {
    if (type == detailsType) {
      final t = _text(args['title']);
      return t == null ? 'Read title details' : 'Read details: $t';
    }
    if (type != searchType) return 'Used a tool: $type';
    if (outcome == AiActionOutcome.running) return 'Searching your library';
    final parts = _searchParts();
    final what = parts.isEmpty ? 'your library' : parts.join(', ');
    return byApp && note != noFiltersNote
        ? 'Model did not search, app searched instead: $what'
        : 'Searched: $what';
  }

  /// '28 found' once the search is over; null before then or for details.
  String? get foundLabel {
    final n = count;
    if (n == null || type != searchType) return null;
    if (outcome == AiActionOutcome.running) return null;
    return n == 0 ? 'None found' : '$n found';
  }

  List<String> _searchParts() {
    final parts = <String>[];
    void add(String key, [String prefix = '']) {
      final v = args[key];
      final items = v is List ? v.map(_text).nonNulls.toList() : [_text(v)];
      for (final i in items.nonNulls) {
        parts.add('$prefix$i');
      }
    }

    final kind = _text(args['kind']);
    if (kind != null) parts.add(kind);
    add('genres');
    add('exclude_genres', 'not ');
    add('avoiding', 'no ');
    add('person');
    add('similar_to', 'like ');
    add('keywords');
    add('language');
    final from = _text(args['year_from']);
    final to = _text(args['year_to']);
    if (from != null && to != null) {
      parts.add(from == to ? 'from $from' : 'from $from to $to');
    } else if (from != null) {
      parts.add('from $from on');
    } else if (to != null) {
      parts.add('up to $to');
    }
    final mins = args['max_minutes'];
    if (mins is num && mins > 0) parts.add('under ${_duration(mins.round())}');
    add('title');
    return parts;
  }

  static String? _text(Object? v) {
    if (v == null) return null;
    final s = '$v'.trim();
    return s.isEmpty ? null : s;
  }

  static String _duration(int minutes) {
    if (minutes % 60 == 0) {
      final h = minutes ~/ 60;
      return h == 1 ? '1 hour' : '$h hours';
    }
    return '$minutes minutes';
  }

  @override
  bool operator ==(Object other) =>
      other is AiAction &&
      other.type == type &&
      jsonEncode(other.args) == jsonEncode(args) &&
      listEquals(other.relaxed, relaxed) &&
      other.count == count &&
      listEquals(other.titles, titles) &&
      other.outcome == outcome &&
      other.byApp == byApp &&
      other.note == note &&
      other.durationMs == durationMs;

  @override
  int get hashCode => Object.hash(
    type,
    jsonEncode(args),
    Object.hashAll(relaxed),
    count,
    Object.hashAll(titles),
    outcome,
    byApp,
    note,
    durationMs,
  );
}
