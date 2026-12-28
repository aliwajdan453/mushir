import 'dart:io';

import 'package:drift/drift.dart' show OrderingTerm, Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:movies_app/core/database/ai_sessions_database.dart';
import 'package:sqlite3/sqlite3.dart' as raw;

const _v1Ddl = '''
CREATE TABLE "ai_sessions" (
  "id" INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
  "uid" TEXT NOT NULL UNIQUE,
  "started_at" INTEGER NOT NULL,
  "ended_at" INTEGER NULL,
  "end_reason" TEXT NULL,
  "model_id" TEXT NOT NULL,
  "model_file" TEXT NOT NULL,
  "model_size_bytes" INTEGER NOT NULL,
  "requested_backend" TEXT NOT NULL,
  "active_backend" TEXT NULL,
  "context_tokens" INTEGER NOT NULL DEFAULT 0,
  "download_ms" INTEGER NULL,
  "load_ms" INTEGER NULL,
  "platform" TEXT NOT NULL,
  "os_version" TEXT NOT NULL,
  "memory_before_bytes" INTEGER NULL,
  "memory_loaded_bytes" INTEGER NULL,
  "memory_after_unload_bytes" INTEGER NULL,
  "error" TEXT NULL
);
CREATE TABLE "ai_turns" (
  "id" INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
  "session_id" INTEGER NOT NULL REFERENCES ai_sessions (id) ON DELETE CASCADE,
  "created_at" INTEGER NOT NULL,
  "media_type" TEXT NOT NULL,
  "prompt" TEXT NOT NULL,
  "context_titles" TEXT NOT NULL,
  "reply" TEXT NOT NULL DEFAULT '',
  "status" TEXT NOT NULL,
  "error" TEXT NULL,
  "max_output_tokens" INTEGER NOT NULL,
  "random_seed" INTEGER NULL,
  "input_tokens" INTEGER NULL,
  "output_tokens" INTEGER NULL,
  "tokens_estimated" INTEGER NOT NULL DEFAULT 0
    CHECK ("tokens_estimated" IN (0, 1)),
  "ttft_ms" INTEGER NULL,
  "duration_ms" INTEGER NULL,
  "memory_peak_bytes" INTEGER NULL
);
''';

const _emoji = 'Reply \u{1F600} "quoted" it\'s\nnew line';
const _prompt = 'Prompt \u{1F3AC} "q"\nline two';

final _t1 = DateTime.utc(2024, 3, 1, 12);
final _t2 = DateTime.utc(2024, 3, 2, 8, 30);

void _seedV1(String path) {
  final db = raw.sqlite3.open(path);
  db.execute(_v1Ddl);
  db.execute(
    'INSERT INTO ai_sessions (uid, started_at, ended_at, end_reason, model_id, '
    'model_file, model_size_bytes, requested_backend, active_backend, '
    'context_tokens, download_ms, load_ms, platform, os_version, '
    'memory_before_bytes, memory_loaded_bytes, memory_after_unload_bytes, '
    'error) VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)',
    [
      'uid-one',
      _t1.millisecondsSinceEpoch ~/ 1000,
      _t1.millisecondsSinceEpoch ~/ 1000 + 300,
      'unloaded',
      'qwen \u{1F916}',
      'qwen.bin',
      123456789012,
      'gpu',
      'gpu',
      4096,
      1500,
      900,
      'ios',
      '18.0',
      100,
      200,
      150,
      null,
    ],
  );
  db.execute(
    'INSERT INTO ai_sessions (uid, started_at, model_id, model_file, '
    'model_size_bytes, requested_backend, platform, os_version, error) '
    'VALUES (?,?,?,?,?,?,?,?,?)',
    [
      'uid-two',
      _t2.millisecondsSinceEpoch ~/ 1000,
      'gemma',
      'gemma.bin',
      1,
      'cpu',
      'android',
      '15',
      'failed "to" load\nline',
    ],
  );
  const turn =
      'INSERT INTO ai_turns (session_id, created_at, media_type, prompt, '
      'context_titles, reply, status, error, max_output_tokens, random_seed, '
      'input_tokens, output_tokens, tokens_estimated, ttft_ms, duration_ms, '
      'memory_peak_bytes) VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)';
  final at = _t1.millisecondsSinceEpoch ~/ 1000;
  db.execute(turn, [
    1, at, 'movie', _prompt, '[{"id":1,"title":"T\u{1F3AC}"}]', _emoji, 'done',
    null, 512, 7, 10, 20, 1, 300, 4000, 999, //
  ]);
  db.execute(turn, [
    1, at + 5, 'tv', 'p2', '[]', '', 'error', 'boom "x"\n', 256, null, null,
    null, 0, null, null, null, //
  ]);
  db.execute(turn, [
    2, at + 9, 'movie', 'p3', '[]', 'r3', 'done', null, 128, 1, 2, 3, 0, 4, 5,
    6, //
  ]);
  db.execute('PRAGMA user_version = 1');
  db.close();
}

Future<Set<String>> _columns(AiSessionsDatabase db, String table) async {
  final rows = await db.customSelect('PRAGMA table_info($table)').get();
  return {
    for (final r in rows)
      [
        r.read<String>('name'),
        r.read<String>('type'),
        r.read<int>('notnull'),
        r.data['dflt_value'],
        r.read<int>('pk'),
      ].join('|'),
  };
}

Future<int> _version(AiSessionsDatabase db) async =>
    (await db.customSelect('PRAGMA user_version').getSingle()).read<int>(
      'user_version',
    );

void _seedV2(String path) {
  _seedV1(path);
  final db = raw.sqlite3.open(path);
  db.execute('ALTER TABLE ai_turns ADD COLUMN request TEXT NULL');
  db.execute('PRAGMA user_version = 2');
  db.close();
}

Future<Set<String>> _indexes(AiSessionsDatabase db) async {
  final rows = await db.customSelect('PRAGMA index_list(ai_turns)').get();
  return {for (final r in rows) r.read<String>('name')};
}

void main() {
  late Directory dir;
  late String path;
  final open = <AiSessionsDatabase>[];

  AiSessionsDatabase openDb(String p) {
    final db = AiSessionsDatabase.open(p);
    open.add(db);
    return db;
  }

  setUp(() {
    dir = Directory.systemTemp.createTempSync('mushir_ai_upgrade');
    path = '${dir.path}/ai_sessions.sqlite';
    _seedV1(path);
  });

  tearDown(() async {
    for (final db in open) {
      await db.close();
    }
    open.clear();
    dir.deleteSync(recursive: true);
  });

  test('upgrade sets version 4 and keeps every old value', () async {
    final db = openDb(path);
    expect(await _version(db), 4);

    final sessions = await (db.select(
      db.aiSessions,
    )..orderBy([(s) => OrderingTerm.asc(s.id)])).get();
    expect(sessions.map((s) => s.uid), ['uid-one', 'uid-two']);
    final one = sessions[0];
    expect(one.startedAt.toUtc(), _t1);
    expect(one.endedAt!.toUtc(), _t1.add(const Duration(minutes: 5)));
    expect(one.endReason, 'unloaded');
    expect(one.modelId, 'qwen \u{1F916}');
    expect(one.modelFile, 'qwen.bin');
    expect(one.modelSizeBytes, 123456789012);
    expect(one.requestedBackend, 'gpu');
    expect(one.activeBackend, 'gpu');
    expect(one.contextTokens, 4096);
    expect(one.downloadMs, 1500);
    expect(one.loadMs, 900);
    expect(one.platform, 'ios');
    expect(one.osVersion, '18.0');
    expect(one.memoryBeforeBytes, 100);
    expect(one.memoryLoadedBytes, 200);
    expect(one.memoryAfterUnloadBytes, 150);
    expect(one.error, isNull);
    final two = sessions[1];
    expect(two.endedAt, isNull);
    expect(two.endReason, isNull);
    expect(two.activeBackend, isNull);
    expect(two.contextTokens, 0);
    expect(two.error, 'failed "to" load\nline');

    final turns = await (db.select(
      db.aiTurns,
    )..orderBy([(t) => OrderingTerm.asc(t.id)])).get();
    expect(turns, hasLength(3));
    final a = turns[0];
    expect(a.sessionId, 1);
    expect(a.createdAt.toUtc(), _t1);
    expect(a.mediaType, 'movie');
    expect(a.prompt, _prompt);
    expect(a.contextTitles, '[{"id":1,"title":"T\u{1F3AC}"}]');
    expect(a.reply, _emoji);
    expect(a.status, 'done');
    expect(a.error, isNull);
    expect(a.maxOutputTokens, 512);
    expect(a.randomSeed, 7);
    expect(a.inputTokens, 10);
    expect(a.outputTokens, 20);
    expect(a.tokensEstimated, isTrue);
    expect(a.ttftMs, 300);
    expect(a.durationMs, 4000);
    expect(a.memoryPeakBytes, 999);
    final b = turns[1];
    expect(b.mediaType, 'tv');
    expect(b.reply, '');
    expect(b.error, 'boom "x"\n');
    expect(b.randomSeed, isNull);
    expect(b.inputTokens, isNull);
    expect(b.tokensEstimated, isFalse);
    expect(b.ttftMs, isNull);
    expect(turns[2].sessionId, 2);
    expect(turns[2].reply, 'r3');
  });

  test('request is null on old rows', () async {
    final db = openDb(path);
    final turns = await db.select(db.aiTurns).get();
    expect(turns, hasLength(3));
    expect(turns.map((t) => t.request), everyElement(isNull));
  });

  test('a new turn with a request saves and reads back', () async {
    final db = openDb(path);
    const request = 'Something \u{1F37F} like "Heat"\nplease';
    final id = await db
        .into(db.aiTurns)
        .insert(
          AiTurnsCompanion.insert(
            sessionId: 2,
            createdAt: _t2,
            mediaType: 'any',
            request: const Value(request),
            prompt: 'p',
            contextTitles: '[]',
            status: 'done',
            maxOutputTokens: 64,
          ),
        );
    final row = await (db.select(
      db.aiTurns,
    )..where((t) => t.id.equals(id))).getSingle();
    expect(row.request, request);
    expect(row.mediaType, 'any');
    expect(
      (await db.select(db.aiTurns).get()).where((t) => t.request != null),
      hasLength(1),
    );
  });

  test('deleting a session still removes its turns', () async {
    final db = openDb(path);
    await (db.delete(
      db.aiSessions,
    )..where((s) => s.uid.equals('uid-one'))).go();
    final turns = await db.select(db.aiTurns).get();
    expect(turns.map((t) => t.sessionId), [2]);
  });

  test('reopening the upgraded file works', () async {
    final first = openDb(path);
    await first
        .into(first.aiTurns)
        .insert(
          AiTurnsCompanion.insert(
            sessionId: 1,
            createdAt: _t1,
            mediaType: 'movie',
            request: const Value('kept'),
            prompt: 'p',
            contextTitles: '[]',
            status: 'done',
            maxOutputTokens: 1,
          ),
        );
    await first.close();
    open.remove(first);

    final second = openDb(path);
    expect(await _version(second), 4);
    final turns = await second.select(second.aiTurns).get();
    expect(turns, hasLength(4));
    expect(turns.where((t) => t.request == 'kept'), hasLength(1));
    expect(await second.select(second.aiSessions).get(), hasLength(2));
  });

  test('a fresh database has the same columns as an upgraded one', () async {
    final upgraded = openDb(path);
    final fresh = openDb('${dir.path}/fresh.sqlite');
    expect(await _version(fresh), 4);
    for (final table in ['ai_sessions', 'ai_turns']) {
      expect(
        await _columns(upgraded, table),
        await _columns(fresh, table),
        reason: table,
      );
    }
    expect(
      (await _columns(fresh, 'ai_turns')).any((c) => c.startsWith('request|')),
      isTrue,
    );
  });

  test(
    'a version 2 file upgrades to 4, keeps rows and gets the index',
    () async {
      final v2 = '${dir.path}/v2.sqlite';
      _seedV2(v2);
      final db = openDb(v2);
      expect(await _version(db), 4);
      expect(await db.select(db.aiSessions).get(), hasLength(2));
      expect(await db.select(db.aiTurns).get(), hasLength(3));
      expect(await _indexes(db), contains('ai_turns_session'));
    },
  );

  test('fresh, v1 and v2 files all have the session index', () async {
    final v2 = '${dir.path}/v2.sqlite';
    _seedV2(v2);
    for (final p in [path, v2, '${dir.path}/fresh.sqlite']) {
      expect(
        await _indexes(openDb(p)),
        contains('ai_turns_session'),
        reason: p,
      );
    }
  });

  test('a version 3 file upgrades to 4, keeps rows, actions null', () async {
    final v3 = '${dir.path}/v3.sqlite';
    _seedV2(v3);
    final r = raw.sqlite3.open(v3);
    r.execute('CREATE INDEX "ai_turns_session" ON "ai_turns" ("session_id")');
    r.execute('PRAGMA user_version = 3');
    r.close();
    final db = openDb(v3);
    expect(await _version(db), 4);
    final turns = await db.select(db.aiTurns).get();
    expect(turns, hasLength(3));
    expect(turns.map((t) => t.actions), everyElement(isNull));
    expect(turns.map((t) => t.reply), contains(_emoji));
    expect(await _indexes(db), contains('ai_turns_session'));
  });

  test('actions column saves and reads back; fresh has it', () async {
    final db = openDb('${dir.path}/fresh.sqlite');
    expect(
      (await _columns(db, 'ai_turns')).any((c) => c.startsWith('actions|')),
      isTrue,
    );
    final sid = await db
        .into(db.aiSessions)
        .insert(
          AiSessionsCompanion.insert(
            uid: 'x',
            startedAt: _t1,
            modelId: 'm',
            modelFile: 'f',
            modelSizeBytes: 1,
            requestedBackend: 'cpu',
            platform: 'ios',
            osVersion: '18',
          ),
        );
    await db
        .into(db.aiTurns)
        .insert(
          AiTurnsCompanion.insert(
            sessionId: sid,
            createdAt: _t1,
            mediaType: 'movie',
            actions: const Value('[{"type":"search"}]'),
            prompt: 'p',
            contextTitles: '[]',
            status: 'done',
            maxOutputTokens: 1,
          ),
        );
    expect(
      (await db.select(db.aiTurns).getSingle()).actions,
      '[{"type":"search"}]',
    );
  });
}
