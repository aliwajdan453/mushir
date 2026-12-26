import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' show Rect;

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movies_app/core/database/ai_sessions_database.dart';
import 'package:movies_app/core/database/ai_sessions_database_provider.dart';
import 'package:movies_app/core/database/app_database.dart';
import 'package:movies_app/core/database/app_database_provider.dart';
import 'package:movies_app/modules/discover/view_models/deck.dart';
import 'package:movies_app/shared/backup/models/backup_codec.dart';
import 'package:movies_app/shared/backup/models/backup_data.dart';
import 'package:movies_app/shared/backup/providers/backup_providers.dart';
import 'package:movies_app/shared/backup/repo/backup_repository.dart';
import 'package:movies_app/shared/backup/view_models/backup.dart';
import 'package:movies_app/shared/onboarding/view_models/onboarding.dart';
import 'package:movies_app/shared/titles/models/browse_query.dart';
import 'package:movies_app/shared/titles/models/title_view.dart';
import 'package:movies_app/shared/titles/repo/title_repository.dart';
import 'package:movies_app/shared/titles/view_models/browse.dart';
import 'package:movies_app/shared/titles/view_models/marks.dart';

import '../../support/fake_backup.dart';
import '../../support/test_catalog.dart';

final _t0 = DateTime.utc(2024, 3, 1, 12);
final _exportedAt = DateTime.utc(2025, 1, 2, 3, 4, 5);

class _Phone {
  _Phone(this.dir, {String user = 'user.sqlite'})
    : db = openDb(dir, userFile: '${dir.path}/$user'),
      ai = AiSessionsDatabase(NativeDatabase.memory()) {
    titles = TitleRepository(db);
    repo = BackupRepository(titles, db, ai);
  }

  final Directory dir;
  final AppDatabase db;
  final AiSessionsDatabase ai;
  late final TitleRepository titles;
  late final BackupRepository repo;

  Future<void> mark(
    int id, {
    String type = 'movie',
    bool watched = false,
    int? rating,
    String? review,
    DateTime? updatedAt,
    DateTime? watchedAt,
    bool favorite = false,
    bool watchlisted = false,
  }) => db
      .into(db.userMarks)
      .insertOnConflictUpdate(
        UserMark(
          titleId: id,
          type: type,
          watched: watched,
          rating: rating,
          notInterested: false,
          favorite: favorite,
          watchlisted: watchlisted,
          review: review,
          watchedAt: watchedAt,
          updatedAt: updatedAt,
        ),
      );

  Future<void> session(String uid, {int turns = 1, DateTime? at}) async {
    final id = await ai
        .into(ai.aiSessions)
        .insert(
          AiSessionsCompanion.insert(
            uid: uid,
            startedAt: at ?? _t0,
            endedAt: Value(_t0.add(const Duration(minutes: 5))),
            endReason: const Value('unloaded'),
            modelId: 'qwen',
            modelFile: 'qwen.bin',
            modelSizeBytes: 123456789012,
            requestedBackend: 'gpu',
            activeBackend: const Value('gpu'),
            contextTokens: const Value(4096),
            platform: 'ios',
            osVersion: '18.0',
            memoryBeforeBytes: const Value(100),
          ),
        );
    for (var i = 0; i < turns; i++) {
      await ai
          .into(ai.aiTurns)
          .insert(
            AiTurnsCompanion.insert(
              sessionId: id,
              createdAt: _t0.add(Duration(seconds: i)),
              mediaType: 'movie',
              prompt: 'Prompt "$i"\nline two',
              contextTitles: jsonEncode([
                {'id': i, 'title': 'T\u{1F3AC}$i'},
              ]),
              reply: const Value('Reply \u{1F600} "quoted"\nnew line'),
              status: 'done',
              maxOutputTokens: 512,
              randomSeed: Value(i),
              tokensEstimated: const Value(true),
            ),
          );
    }
  }

  Future<List<UserMark>> marks() => db.select(db.userMarks).get();

  Future<String> snapshot() async =>
      utf8.decode(await encodeBackup(await repo.collect(now: _exportedAt)));

  Future<void> close() async {
    await db.close();
    await ai.close();
  }
}

BackupMark _mark(
  int id, {
  String type = 'movie',
  bool watched = true,
  int? rating,
  String? review,
  DateTime? updatedAt,
  DateTime? watchedAt,
}) => BackupMark(
  id: id,
  type: type,
  watched: watched,
  rating: rating,
  review: review,
  updatedAt: updatedAt,
  watchedAt: watchedAt,
);

BackupSession _session(String uid, {int turns = 1}) => BackupSession(
  uid: uid,
  startedAt: _t0,
  modelId: 'qwen',
  modelFile: 'qwen.bin',
  modelSizeBytes: 1,
  requestedBackend: 'cpu',
  platform: 'android',
  osVersion: '15',
  turns: [
    for (var i = 0; i < turns; i++)
      BackupTurn(
        createdAt: _t0,
        mediaType: 'movie',
        prompt: 'p',
        contextTitles: const [],
        status: 'done',
        maxOutputTokens: 512,
      ),
  ],
);

BackupData _data({
  List<BackupMark> marks = const [],
  List<BackupSession> sessions = const [],
  bool onboardingDone = false,
}) => BackupData(
  exportedAt: _exportedAt,
  marks: marks,
  onboardingDone: onboardingDone,
  sessions: sessions,
);

Uint8List _json(Map<String, Object?> json) =>
    Uint8List.fromList(utf8.encode(jsonEncode(json)));

Map<String, Object?> _file({
  Object? format = 1,
  List<Object?>? marks,
  List<Object?>? sessions,
}) => {
  'app': 'mushir',
  'format': format,
  'exportedAt': '2025-01-01T00:00:00Z',
  'marks': marks ?? [],
  'onboardingDone': false,
  'aiSessions': sessions ?? [],
};

Map<String, Object?> _rawSession({String? uid = 'u1'}) => {
  'uid': ?uid,
  'startedAt': '2024-03-01T12:00:00Z',
  'modelId': 'a',
  'modelFile': 'a.bin',
  'modelSizeBytes': 1,
  'requestedBackend': 'cpu',
  'platform': 'ios',
  'osVersion': '18',
  'turns': [],
};

void main() {
  late Directory dir;
  late _Phone phone;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('mushir_backup_test');
    phone = _Phone(dir);
  });

  tearDown(() async {
    await phone.close();
    dir.deleteSync(recursive: true);
  });

  Future<_Phone> freshPhone() async {
    final other = Directory.systemTemp.createTempSync('mushir_backup_new');
    final p = _Phone(other);
    addTearDown(() async {
      await p.close();
      other.deleteSync(recursive: true);
    });
    return p;
  }

  group('round trip', () {
    test('export, empty phone, import gives identical data', () async {
      await phone.mark(
        1,
        watched: true,
        rating: 5,
        review: 'Loved it \u{1F600} "quoted"\nsecond line',
        watchedAt: _t0,
        updatedAt: _t0.add(const Duration(days: 1)),
        favorite: true,
      );
      await phone.mark(2, watchlisted: true);
      await phone.mark(3, type: 'tv', watched: true, updatedAt: _t0);
      await phone.mark(9999, watched: true, updatedAt: _t0); // not in catalog
      await phone.titles.writeState(onboardingFlag, '1');
      await phone.session('a' * 32, turns: 2);
      await phone.session(
        'b' * 32,
        turns: 0,
        at: _t0.add(const Duration(days: 1)),
      );

      final bytes = await encodeBackup(
        await phone.repo.collect(now: _exportedAt),
      );
      final file = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
      expect(file['app'], 'mushir');
      expect(file['format'], 1);
      final first = (file['marks'] as List).first as Map<String, dynamic>;
      expect(first['title'], 'Movie 1');
      expect(first['year'], isA<int>());
      final session =
          (file['aiSessions'] as List<Object?>).first! as Map<String, dynamic>;
      final turn =
          (session['turns'] as List<Object?>).first! as Map<String, dynamic>;
      expect(turn['contextTitles'], isA<List<Object?>>());
      expect(turn.containsKey('id'), isFalse);

      final empty = await freshPhone();
      final result = await empty.repo.apply(await decodeBackup(bytes));
      expect(result.marks, 4);
      expect(result.sessions, 2);
      expect(await empty.snapshot(), await phone.snapshot());
      expect(await empty.marks(), unorderedEquals(await phone.marks()));
      expect(await empty.titles.readState(onboardingFlag), '1');
      final restored = (await empty.marks()).firstWhere((m) => m.titleId == 1);
      expect(restored.review, 'Loved it \u{1F600} "quoted"\nsecond line');
      expect(restored.watchedAt, _t0.toLocal());
    });

    test('nothing to export is still a valid file', () async {
      final bytes = await encodeBackup(await phone.repo.collect());
      final data = await decodeBackup(bytes);
      expect(data.marks, isEmpty);
      expect(data.sessions, isEmpty);
      expect(data.onboardingDone, isFalse);
    });

    test('file name carries the date', () {
      expect(
        backupFileName(DateTime(2025, 7, 4, 10)),
        'mushir-backup-2025-07-04.json',
      );
    });
  });

  group('merging marks', () {
    final older = _t0;
    final newer = _t0.add(const Duration(hours: 1));

    Future<UserMark> row() async => (await phone.marks()).single;

    test('newer file row wins', () async {
      await phone.mark(1, watched: true, rating: 2, updatedAt: older);
      final result = await phone.repo.apply(
        _data(marks: [_mark(1, rating: 5, updatedAt: newer)]),
      );
      expect(result.marks, 1);
      expect((await row()).rating, 5);
      expect((await row()).updatedAt, newer.toLocal());
    });

    test('newer phone row wins', () async {
      await phone.mark(1, watched: true, rating: 2, updatedAt: newer);
      final result = await phone.repo.apply(
        _data(marks: [_mark(1, rating: 5, updatedAt: older)]),
      );
      expect(result.marks, 0);
      expect((await row()).rating, 2);
    });

    test('a tie keeps the phone row', () async {
      await phone.mark(1, watched: true, rating: 2, updatedAt: older);
      await phone.repo.apply(
        _data(marks: [_mark(1, rating: 5, updatedAt: older)]),
      );
      expect((await row()).rating, 2);
    });

    test('two missing dates keep the phone row', () async {
      await phone.mark(1, watched: true, rating: 2);
      await phone.repo.apply(_data(marks: [_mark(1, rating: 5)]));
      expect((await row()).rating, 2);
    });

    test(
      'a missing date loses to a date, and a date beats a missing one',
      () async {
        await phone.mark(1, watched: true, rating: 2, updatedAt: older);
        await phone.repo.apply(_data(marks: [_mark(1, rating: 5)]));
        expect((await row()).rating, 2);

        await phone.mark(2, watched: true, rating: 2);
        await phone.repo.apply(
          _data(marks: [_mark(2, rating: 4, updatedAt: older)]),
        );
        final two = (await phone.marks()).firstWhere((m) => m.titleId == 2);
        expect(two.rating, 4);
      },
    );

    test('same id with another type is another title', () async {
      await phone.mark(1, watched: true, updatedAt: older);
      await phone.repo.apply(
        _data(
          marks: [_mark(1, type: 'tv', updatedAt: newer)],
        ),
      );
      expect((await phone.marks()).length, 2);
    });

    test('a mark outside the catalog survives', () async {
      await phone.repo.apply(
        _data(
          marks: [_mark(777777, updatedAt: older, review: 'kept')],
        ),
      );
      final kept = (await phone.marks()).single;
      expect(kept.titleId, 777777);
      expect(kept.review, 'kept');
    });

    test('importing the same file twice changes nothing', () async {
      final data = _data(
        marks: [
          _mark(1, updatedAt: older),
          _mark(2, rating: 3),
        ],
        sessions: [_session('s1', turns: 2)],
        onboardingDone: true,
      );
      final first = await phone.repo.apply(data);
      expect(first.marks, 2);
      expect(first.sessions, 1);
      final before = await phone.snapshot();
      final second = await phone.repo.apply(data);
      expect(second.isEmpty, isTrue);
      expect(second.onboardingSet, isFalse);
      expect(await phone.snapshot(), before);
    });
  });

  group('sessions and onboarding', () {
    test('known uids are skipped', () async {
      await phone.session('s1');
      final result = await phone.repo.apply(
        _data(sessions: [_session('s1', turns: 3), _session('s2')]),
      );
      expect(result.sessions, 1);
      expect(await phone.ai.select(phone.ai.aiTurns).get(), hasLength(2));
    });

    test('done flag is set, never cleared', () async {
      await phone.repo.apply(_data());
      expect(await phone.titles.readState(onboardingFlag), isNull);
      final result = await phone.repo.apply(_data(onboardingDone: true));
      expect(result.onboardingSet, isTrue);
      expect(await phone.titles.readState(onboardingFlag), '1');
      await phone.repo.apply(_data());
      expect(await phone.titles.readState(onboardingFlag), '1');
    });

    test('first-run import forces the flag', () async {
      await phone.repo.apply(_data(), forceOnboardingDone: true);
      expect(await phone.titles.readState(onboardingFlag), '1');
    });

    test('a failing sessions write rolls the marks back', () async {
      await phone.ai.customStatement('DROP TABLE ai_turns');
      await expectLater(
        phone.repo.apply(
          _data(
            marks: [_mark(1, updatedAt: _t0)],
            sessions: [_session('s1')],
            onboardingDone: true,
          ),
        ),
        throwsA(anything),
      );
      expect(await phone.marks(), isEmpty);
      expect(await phone.titles.readState(onboardingFlag), isNull);
      expect(await phone.ai.select(phone.ai.aiSessions).get(), isEmpty);
    });
  });

  group('validation', () {
    final cases = <String, (Uint8List, String)>{
      'not json': (Uint8List.fromList(utf8.encode('hello')), 'not a Mushir'),
      'json array': (Uint8List.fromList(utf8.encode('[]')), 'not a Mushir'),
      'other app': (_json({..._file(), 'app': 'other'}), 'not a Mushir'),
      'newer format': (_json(_file(format: 2)), 'newer version of Mushir'),
      'format as text': (_json(_file(format: '1')), 'damaged'),
      'rating 6': (
        _json(
          _file(
            marks: [
              {'id': 1, 'type': 'movie', 'rating': 6},
            ],
          ),
        ),
        'damaged',
      ),
      'rating 0': (
        _json(
          _file(
            marks: [
              {'id': 1, 'type': 'movie', 'rating': 0},
            ],
          ),
        ),
        'damaged',
      ),
      'unknown type': (
        _json(
          _file(
            marks: [
              {'id': 1, 'type': 'game'},
            ],
          ),
        ),
        'damaged',
      ),
      'id as text': (
        _json(
          _file(
            marks: [
              {'id': '1', 'type': 'movie'},
            ],
          ),
        ),
        'damaged',
      ),
      'flag as number': (
        _json(
          _file(
            marks: [
              {'id': 1, 'type': 'movie', 'watched': 1},
            ],
          ),
        ),
        'damaged',
      ),
      'bad date': (
        _json(
          _file(
            marks: [
              {'id': 1, 'type': 'movie', 'updatedAt': 'yesterday'},
            ],
          ),
        ),
        'damaged',
      ),
      'missing uid': (
        _json(_file(sessions: [_rawSession(uid: null)])),
        'damaged',
      ),
      'empty uid': (_json(_file(sessions: [_rawSession(uid: '')])), 'damaged'),
      'marks not a list': (_json({..._file(), 'marks': 'x'}), 'damaged'),
    };

    for (final entry in cases.entries) {
      test('rejects ${entry.key} and writes nothing', () async {
        final files = FakeBackupFiles()..picked = entry.value.$1;
        final c = _container(phone, files);
        await phone.mark(1, watched: true, updatedAt: _t0);
        await phone.session('s1');
        final before = await phone.snapshot();

        await expectLater(
          c.read(backupProvider.notifier).choose(),
          throwsA(
            isA<BackupException>().having(
              (e) => e.message,
              'message',
              contains(entry.value.$2),
            ),
          ),
        );
        expect(await phone.snapshot(), before);
        expect(c.read(backupProvider), isFalse);
      });
    }

    test('unknown extra keys are ignored', () async {
      final json = _file(
        marks: [
          {'id': 1, 'type': 'movie', 'watched': true, 'mood': 'great'},
        ],
      )..['future'] = {'a': 1};
      final data = await decodeBackup(_json(json));
      expect(data.marks.single.watched, isTrue);
    });

    test('a file over 50 MB is refused', () async {
      expect(
        () => parseBackup(Uint8List(backupMaxBytes + 1)),
        throwsA(isA<BackupException>()),
      );
    });

    test('a byte order mark is tolerated', () async {
      final bytes = Uint8List.fromList([0xEF, 0xBB, 0xBF, ..._json(_file())]);
      expect((await decodeBackup(bytes)).marks, isEmpty);
    });
  });

  group('view model', () {
    test('cancelling the picker is not an error and changes nothing', () async {
      final files = FakeBackupFiles();
      final c = _container(phone, files);
      final before = await phone.snapshot();
      expect(await c.read(backupProvider.notifier).choose(), isNull);
      expect(await phone.snapshot(), before);
    });

    test('export hands the file to the share sheet', () async {
      await phone.mark(1, watched: true, updatedAt: _t0);
      final files = FakeBackupFiles();
      final c = _container(phone, files);
      await c.read(backupProvider.notifier).export(Rect.zero);
      expect(files.shared.single.name, startsWith('mushir-backup-'));
      final data = await decodeBackup(files.shared.single.bytes);
      expect(data.marks.single.id, 1);
      expect(c.read(backupProvider), isFalse);
    });

    test('a share failure surfaces and clears the busy flag', () async {
      final files = FakeBackupFiles()..shareError = StateError('no space');
      final c = _container(phone, files);
      await expectLater(
        c.read(backupProvider.notifier).export(Rect.zero),
        throwsStateError,
      );
      expect(c.read(backupProvider), isFalse);
    });

    test(
      'import publishes marks and flips onboarding without restart',
      () async {
        final files = FakeBackupFiles();
        final c = _container(phone, files);
        final published = <List<TitleMark>>[];
        c.listen(marksProvider, (_, batch) => published.add(batch));
        expect(await c.read(onboardingProvider.future), isFalse);

        final result = await c
            .read(backupProvider.notifier)
            .import(
              _data(
                marks: [
                  _mark(1, updatedAt: _t0),
                  _mark(2, updatedAt: _t0),
                ],
                onboardingDone: true,
              ),
            );
        expect(result.marks, 2);
        expect(published.single.map((m) => m.id), unorderedEquals([1, 2]));
        expect(c.read(onboardingProvider).value, isTrue);
      },
    );

    test('Browse picks up a large batch', () async {
      final c = _container(phone, FakeBackupFiles());
      const query = BrowseQuery(
        type: 'movie',
        filter: LibraryFilter.watched,
        sort: BrowseSort.recentlyMarked,
      );
      c.listen(browseProvider(query), (_, _) {});
      expect((await c.read(browseProvider(query).future)).titles, isEmpty);

      await c
          .read(backupProvider.notifier)
          .import(
            _data(
              marks: [for (var i = 1; i <= 100; i++) _mark(i, updatedAt: _t0)],
            ),
          );
      await Future<void>.delayed(const Duration(milliseconds: 200));
      final page = await c.read(browseProvider(query).future);
      expect(page.titles, hasLength(60));
      expect(page.hasMore, isTrue);
    });

    test('Deck drops imported titles it was showing', () async {
      final c = _container(phone, FakeBackupFiles());
      c.listen(deckProvider('movie'), (_, _) {});
      final shown = (await c.read(deckProvider('movie').future))
          .map((t) => t.id)
          .toList();
      expect(shown.take(20), isNotEmpty);
      final gone = shown.take(20).toList();

      await c
          .read(backupProvider.notifier)
          .import(
            _data(marks: [for (final id in gone) _mark(id, updatedAt: _t0)]),
          );
      await Future<void>.delayed(const Duration(milliseconds: 200));
      final after = (await c.read(deckProvider('movie').future))
          .map((t) => t.id);
      expect(after.toSet().intersection(gone.toSet()), isEmpty);
      expect(after, isNotEmpty);
    });
  });

  test('5,000 marks and 200 sessions import in reasonable time', () async {
    final big = _data(
      marks: [
        for (var i = 1; i <= 5000; i++)
          _mark(
            i,
            type: i.isEven ? 'movie' : 'tv',
            rating: i % 5 + 1,
            review: 'Review $i \u{1F600}',
            updatedAt: _t0.add(Duration(seconds: i)),
            watchedAt: _t0,
          ),
      ],
      sessions: [for (var i = 0; i < 200; i++) _session('s$i', turns: 3)],
    );
    final watch = Stopwatch()..start();
    final bytes = await encodeBackup(big);
    final decoded = await decodeBackup(bytes);
    final result = await phone.repo.apply(decoded);
    watch.stop();
    // ignore: avoid_print
    print('5000 marks + 200 sessions: ${watch.elapsedMilliseconds} ms');
    expect(result.marks, 5000);
    expect(result.sessions, 200);
    expect(watch.elapsed, lessThan(const Duration(seconds: 15)));
  });
}

ProviderContainer _container(_Phone phone, FakeBackupFiles files) {
  final c = ProviderContainer(
    overrides: [
      appDatabaseProvider.overrideWith((ref) async => phone.db),
      aiSessionsDatabaseProvider.overrideWith((ref) async => phone.ai),
      backupFilesProvider.overrideWithValue(files),
    ],
  );
  addTearDown(c.dispose);
  return c;
}
