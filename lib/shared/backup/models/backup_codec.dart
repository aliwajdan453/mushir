import 'dart:convert';
import 'dart:isolate';
import 'dart:typed_data';

import 'backup_data.dart';

const backupApp = 'mushir';
const backupFormat = 1;
const backupMaxBytes = 50 * 1024 * 1024;

const _types = {'movie', 'tv'};

String backupFileName(DateTime now) {
  final d = now.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  return 'mushir-backup-${d.year}-${two(d.month)}-${two(d.day)}.json';
}

Future<Uint8List> encodeBackup(BackupData data) =>
    Isolate.run(() => _encode(data));

Future<BackupData> decodeBackup(Uint8List bytes) =>
    Isolate.run(() => parseBackup(bytes));

Uint8List _encode(BackupData data) {
  final json = {
    'app': backupApp,
    'format': backupFormat,
    'exportedAt': data.exportedAt.toUtc().toIso8601String(),
    'marks': [for (final m in data.marks) _markJson(m)],
    'onboardingDone': data.onboardingDone,
    'aiSessions': [for (final s in data.sessions) _sessionJson(s)],
  };
  return Uint8List.fromList(utf8.encode(jsonEncode(json)));
}

String? _date(DateTime? value) => value?.toUtc().toIso8601String();

Map<String, Object?> _markJson(BackupMark m) => {
  'id': m.id,
  'type': m.type,
  if (m.title != null) 'title': m.title,
  if (m.year != null) 'year': m.year,
  'watched': m.watched,
  'rating': m.rating,
  'notInterested': m.notInterested,
  'favorite': m.favorite,
  'watchlisted': m.watchlisted,
  'review': m.review,
  'watchedAt': _date(m.watchedAt),
  'updatedAt': _date(m.updatedAt),
};

Map<String, Object?> _sessionJson(BackupSession s) => {
  'uid': s.uid,
  'startedAt': _date(s.startedAt),
  'endedAt': _date(s.endedAt),
  'endReason': s.endReason,
  'modelId': s.modelId,
  'modelFile': s.modelFile,
  'modelSizeBytes': s.modelSizeBytes,
  'requestedBackend': s.requestedBackend,
  'activeBackend': s.activeBackend,
  'contextTokens': s.contextTokens,
  'downloadMs': s.downloadMs,
  'loadMs': s.loadMs,
  'platform': s.platform,
  'osVersion': s.osVersion,
  'memoryBeforeBytes': s.memoryBeforeBytes,
  'memoryLoadedBytes': s.memoryLoadedBytes,
  'memoryAfterUnloadBytes': s.memoryAfterUnloadBytes,
  'error': s.error,
  'turns': [for (final t in s.turns) _turnJson(t)],
};

Map<String, Object?> _turnJson(BackupTurn t) => {
  'createdAt': _date(t.createdAt),
  'mediaType': t.mediaType,
  'request': t.request,
  'actions': t.actions,
  'prompt': t.prompt,
  'contextTitles': t.contextTitles,
  'reply': t.reply,
  'status': t.status,
  'error': t.error,
  'maxOutputTokens': t.maxOutputTokens,
  'randomSeed': t.randomSeed,
  'inputTokens': t.inputTokens,
  'outputTokens': t.outputTokens,
  'tokensEstimated': t.tokensEstimated,
  'ttftMs': t.ttftMs,
  'durationMs': t.durationMs,
  'memoryPeakBytes': t.memoryPeakBytes,
};

/// Validates the whole file; throws [BackupException] before anything is used.
BackupData parseBackup(Uint8List bytes) {
  if (bytes.length > backupMaxBytes) {
    throw const BackupException('That file is too large to be a backup.');
  }
  final Object? root;
  try {
    final hasBom =
        bytes.length >= 3 &&
        bytes[0] == 0xEF &&
        bytes[1] == 0xBB &&
        bytes[2] == 0xBF;
    root = jsonDecode(utf8.decode(hasBom ? bytes.sublist(3) : bytes));
  } on FormatException {
    throw const BackupException('That is not a Mushir backup file.');
  }
  if (root is! Map<String, Object?> || root['app'] != backupApp) {
    throw const BackupException('That is not a Mushir backup file.');
  }
  final format = root['format'];
  if (format is! int || format < 1) throw _damaged();
  if (format > backupFormat) {
    throw const BackupException(
      'That backup was made by a newer version of Mushir. Update the app to '
      'import it.',
    );
  }
  return BackupData(
    exportedAt: _requiredDate(root, 'exportedAt'),
    marks: [for (final m in _list(root, 'marks')) _mark(_map(m))],
    onboardingDone: _bool(root, 'onboardingDone'),
    sessions: _sessions(_list(root, 'aiSessions')),
  );
}

List<BackupSession> _sessions(List<Object?> raw) {
  final seen = <String>{};
  final sessions = <BackupSession>[];
  for (final item in raw) {
    final session = _session(_map(item));
    if (seen.add(session.uid)) sessions.add(session);
  }
  return sessions;
}

BackupException _damaged() =>
    const BackupException('That backup file is damaged or incomplete.');

Map<String, Object?> _map(Object? value) =>
    value is Map<String, Object?> ? value : throw _damaged();

List<Object?> _list(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value == null) return const [];
  return value is List<Object?> ? value : throw _damaged();
}

int _int(Map<String, Object?> json, String key) {
  final value = json[key];
  return value is int ? value : throw _damaged();
}

int? _intOrNull(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value == null) return null;
  return value is int ? value : throw _damaged();
}

bool _bool(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value == null) return false;
  return value is bool ? value : throw _damaged();
}

String _string(Map<String, Object?> json, String key) {
  final value = json[key];
  return value is String ? value : throw _damaged();
}

String? _stringOrNull(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value == null) return null;
  return value is String ? value : throw _damaged();
}

DateTime? _dateOrNull(Map<String, Object?> json, String key) {
  final value = _stringOrNull(json, key);
  if (value == null) return null;
  return DateTime.tryParse(value)?.toUtc() ?? (throw _damaged());
}

DateTime _requiredDate(Map<String, Object?> json, String key) =>
    _dateOrNull(json, key) ?? (throw _damaged());

BackupMark _mark(Map<String, Object?> json) {
  final type = _string(json, 'type');
  if (!_types.contains(type)) throw _damaged();
  final rating = _intOrNull(json, 'rating');
  if (rating != null && (rating < 1 || rating > 5)) throw _damaged();
  return BackupMark(
    id: _int(json, 'id'),
    type: type,
    watched: _bool(json, 'watched'),
    rating: rating,
    notInterested: _bool(json, 'notInterested'),
    favorite: _bool(json, 'favorite'),
    watchlisted: _bool(json, 'watchlisted'),
    review: _stringOrNull(json, 'review'),
    watchedAt: _dateOrNull(json, 'watchedAt'),
    updatedAt: _dateOrNull(json, 'updatedAt'),
  );
}

BackupSession _session(Map<String, Object?> json) {
  final uid = _string(json, 'uid');
  if (uid.isEmpty) throw _damaged();
  return BackupSession(
    uid: uid,
    startedAt: _requiredDate(json, 'startedAt'),
    endedAt: _dateOrNull(json, 'endedAt'),
    endReason: _stringOrNull(json, 'endReason'),
    modelId: _string(json, 'modelId'),
    modelFile: _string(json, 'modelFile'),
    modelSizeBytes: _int(json, 'modelSizeBytes'),
    requestedBackend: _string(json, 'requestedBackend'),
    activeBackend: _stringOrNull(json, 'activeBackend'),
    contextTokens: _intOrNull(json, 'contextTokens') ?? 0,
    downloadMs: _intOrNull(json, 'downloadMs'),
    loadMs: _intOrNull(json, 'loadMs'),
    platform: _string(json, 'platform'),
    osVersion: _string(json, 'osVersion'),
    memoryBeforeBytes: _intOrNull(json, 'memoryBeforeBytes'),
    memoryLoadedBytes: _intOrNull(json, 'memoryLoadedBytes'),
    memoryAfterUnloadBytes: _intOrNull(json, 'memoryAfterUnloadBytes'),
    error: _stringOrNull(json, 'error'),
    turns: [for (final t in _list(json, 'turns')) _turn(_map(t))],
  );
}

BackupTurn _turn(Map<String, Object?> json) => BackupTurn(
  createdAt: _requiredDate(json, 'createdAt'),
  mediaType: _string(json, 'mediaType'),
  request: _stringOrNull(json, 'request'),
  actions: _stringOrNull(json, 'actions'),
  prompt: _string(json, 'prompt'),
  contextTitles: json['contextTitles'] ?? const <Object?>[],
  reply: _stringOrNull(json, 'reply') ?? '',
  status: _string(json, 'status'),
  error: _stringOrNull(json, 'error'),
  maxOutputTokens: _int(json, 'maxOutputTokens'),
  randomSeed: _intOrNull(json, 'randomSeed'),
  inputTokens: _intOrNull(json, 'inputTokens'),
  outputTokens: _intOrNull(json, 'outputTokens'),
  tokensEstimated: _bool(json, 'tokensEstimated'),
  ttftMs: _intOrNull(json, 'ttftMs'),
  durationMs: _intOrNull(json, 'durationMs'),
  memoryPeakBytes: _intOrNull(json, 'memoryPeakBytes'),
);
