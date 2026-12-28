import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movies_app/core/database/ai_sessions_database.dart';
import 'package:movies_app/core/database/ai_sessions_database_provider.dart';
import 'package:movies_app/core/database/app_database.dart';
import 'package:movies_app/core/database/app_database_provider.dart';
import 'package:movies_app/shared/backup/models/backup_codec.dart';
import 'package:movies_app/shared/backup/models/backup_data.dart';
import 'package:movies_app/shared/backup/providers/backup_providers.dart';
import 'package:movies_app/shared/backup/repo/backup_repository.dart';
import 'package:movies_app/shared/backup/view_models/backup.dart';
import 'package:movies_app/shared/titles/repo/title_repository.dart';

import '../../support/fake_backup.dart';
import '../../support/test_catalog.dart';

final _t0 = DateTime.utc(2024, 3, 1, 12);
const _text = 'Something \u{1F37F} like "Heat"\nand it\'s dark';

class _Phone {
  _Phone(this.dir)
    : db = openDb(dir),
      ai = AiSessionsDatabase(NativeDatabase.memory()) {
    repo = BackupRepository(TitleRepository(db), db, ai);
  }

  final Directory dir;
  final AppDatabase db;
  final AiSessionsDatabase ai;
  late final BackupRepository repo;

  Future<void> addTurn(
    String uid, {
    String? request,
    String? actions,
    String mediaType = 'movie',
  }) async {
    final id = await ai
        .into(ai.aiSessions)
        .insert(
          AiSessionsCompanion.insert(
            uid: uid,
            startedAt: _t0,
            modelId: 'qwen',
            modelFile: 'qwen.bin',
            modelSizeBytes: 1,
            requestedBackend: 'cpu',
            platform: 'ios',
            osVersion: '18',
          ),
        );
    await ai
        .into(ai.aiTurns)
        .insert(
          AiTurnsCompanion.insert(
            sessionId: id,
            createdAt: _t0,
            mediaType: mediaType,
            request: Value(request),
            actions: Value(actions),
            prompt: 'p',
            contextTitles: '[]',
            status: 'done',
            maxOutputTokens: 512,
          ),
        );
  }

  Future<List<AiTurn>> turns() => ai.select(ai.aiTurns).get();

  Future<String> snapshot() async => utf8.decode(
    await encodeBackup(await repo.collect(now: DateTime.utc(2025, 1, 2))),
  );

  Future<void> close() async {
    await db.close();
    await ai.close();
  }
}

Map<String, Object?> _turn({Object? request = _absent, String? mediaType}) => {
  'createdAt': '2024-03-01T12:00:00Z',
  'mediaType': mediaType ?? 'movie',
  if (request != _absent) 'request': request,
  'prompt': 'p',
  'contextTitles': <Object?>[],
  'status': 'done',
  'maxOutputTokens': 512,
};

const _absent = Object();

Uint8List _file(List<Map<String, Object?>> turns, {Object? format = 1}) =>
    Uint8List.fromList(
      utf8.encode(
        jsonEncode({
          'app': 'mushir',
          'format': format,
          'exportedAt': '2025-01-01T00:00:00Z',
          'marks': <Object?>[],
          'onboardingDone': false,
          'aiSessions': [
            {
              'uid': 'u1',
              'startedAt': '2024-03-01T12:00:00Z',
              'modelId': 'a',
              'modelFile': 'a.bin',
              'modelSizeBytes': 1,
              'requestedBackend': 'cpu',
              'platform': 'ios',
              'osVersion': '18',
              'turns': turns,
            },
          ],
        }),
      ),
    );

void main() {
  final dirs = <Directory>[];
  final phones = <_Phone>[];

  _Phone newPhone() {
    final dir = Directory.systemTemp.createTempSync('mushir_backup_request');
    dirs.add(dir);
    final p = _Phone(dir);
    phones.add(p);
    return p;
  }

  tearDown(() async {
    for (final p in phones) {
      await p.close();
    }
    for (final d in dirs) {
      d.deleteSync(recursive: true);
    }
    phones.clear();
    dirs.clear();
  });

  test('export then import keeps request text and null', () async {
    final source = newPhone();
    await source.addTurn('a' * 32, request: _text);
    await source.addTurn('b' * 32);

    final bytes = await encodeBackup(await source.repo.collect());
    final file = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
    expect(file['format'], 1);
    final turns = [
      for (final s in file['aiSessions'] as List<dynamic>)
        ...((s as Map<String, dynamic>)['turns'] as List<dynamic>),
    ].cast<Map<String, dynamic>>();
    expect(turns.map((t) => t['request']), unorderedEquals([_text, null]));

    final target = newPhone();
    final result = await target.repo.apply(await decodeBackup(bytes));
    expect(result.sessions, 2);
    final byUid = {
      for (final s in await target.ai.select(target.ai.aiSessions).get())
        s.id: s.uid,
    };
    final restored = {
      for (final t in await target.turns()) byUid[t.sessionId]: t,
    };
    expect(restored['a' * 32]!.request, _text);
    expect(restored['b' * 32]!.request, isNull);
    expect(await target.snapshot(), await source.snapshot());
  });

  test('a file without the request key imports with null', () async {
    final phone = newPhone();
    final data = await decodeBackup(_file([_turn()]));
    expect(data.sessions.single.turns.single.request, isNull);
    await phone.repo.apply(data);
    expect((await phone.turns()).single.request, isNull);
  });

  test('actions round trip, and an old file imports with null', () async {
    const actions = '[{"type":"search","args":{"kind":"movie"}}]';
    final source = newPhone();
    await source.addTurn('a' * 32, actions: actions);
    await source.addTurn('b' * 32);
    final bytes = await encodeBackup(await source.repo.collect());
    final target = newPhone();
    await target.repo.apply(await decodeBackup(bytes));
    expect(
      (await target.turns()).map((t) => t.actions),
      unorderedEquals([actions, null]),
    );
    expect(await target.snapshot(), await source.snapshot());

    final old = await decodeBackup(_file([_turn()]));
    expect(old.sessions.single.turns.single.actions, isNull);
    final phone = newPhone();
    await phone.repo.apply(old);
    expect((await phone.turns()).single.actions, isNull);
  });

  test('mediaType any is accepted and round-trips', () async {
    final source = newPhone();
    final data = await decodeBackup(
      _file([_turn(request: _text, mediaType: 'any')]),
    );
    expect(data.sessions.single.turns.single.mediaType, 'any');
    await source.repo.apply(data);
    expect((await source.turns()).single.mediaType, 'any');

    final bytes = await encodeBackup(await source.repo.collect());
    final target = newPhone();
    await target.repo.apply(await decodeBackup(bytes));
    final row = (await target.turns()).single;
    expect(row.mediaType, 'any');
    expect(row.request, _text);
  });

  for (final bad in <Object>[
    5,
    true,
    1.5,
    ['x'],
    {'a': 1},
  ]) {
    test('request of wrong type $bad is rejected, nothing written', () async {
      final phone = newPhone();
      await phone.addTurn('keep');
      final before = await phone.snapshot();
      final files = FakeBackupFiles()..picked = _file([_turn(request: bad)]);
      final c = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWith((ref) async => phone.db),
          aiSessionsDatabaseProvider.overrideWith((ref) async => phone.ai),
          backupFilesProvider.overrideWithValue(files),
        ],
      );
      addTearDown(c.dispose);

      await expectLater(
        c.read(backupProvider.notifier).choose(),
        throwsA(
          isA<BackupException>().having(
            (e) => e.message,
            'message',
            contains('damaged'),
          ),
        ),
      );
      expect(await phone.snapshot(), before);
      expect(await phone.db.select(phone.db.userMarks).get(), isEmpty);
      expect(await phone.ai.select(phone.ai.aiSessions).get(), hasLength(1));
      expect(await phone.turns(), hasLength(1));
    });
  }

  test('format stays 1', () async {
    expect(backupFormat, 1);
    final file = jsonDecode(
      utf8.decode(await encodeBackup(await newPhone().repo.collect())),
    ) as Map<String, dynamic>;
    expect(file['format'], 1);
  });
}
