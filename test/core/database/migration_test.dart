import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:movies_app/shared/titles/repo/title_repository.dart';
import 'package:sqlite3/sqlite3.dart';

import '../../support/test_catalog.dart';

const _v1Marks = [
  [1870711, 'movie', 1, 4, 0],
  [687163, 'movie', 1, 5, 0],
  [940009, 'movie', 0, null, 1],
  [940009, 'tv', 1, null, 0],
];

void writeV1(String path) {
  final db = sqlite3.open(path);
  db.execute('''
CREATE TABLE "titles" ("id" INTEGER NOT NULL, "title" TEXT NOT NULL, "overview" TEXT NOT NULL, "genre_ids" TEXT NOT NULL, "poster_path" TEXT NULL, "release_date" TEXT NULL, "vote_average" REAL NULL, "original_language" TEXT NOT NULL, "type" TEXT NOT NULL, "list_index" INTEGER NOT NULL, PRIMARY KEY ("id", "type"));
CREATE TABLE "user_marks" ("title_id" INTEGER NOT NULL, "type" TEXT NOT NULL, "watched" INTEGER NOT NULL DEFAULT 0 CHECK ("watched" IN (0, 1)), "rating" INTEGER NULL, "not_interested" INTEGER NOT NULL DEFAULT 0 CHECK ("not_interested" IN (0, 1)), PRIMARY KEY ("title_id", "type"));
INSERT INTO titles VALUES (1,'t','o','[]',null,null,null,'en','movie',0);
PRAGMA user_version = 1;
''');
  for (final m in _v1Marks) {
    db.execute('INSERT INTO user_marks VALUES (?,?,?,?,?)', m);
  }
  db.close();
}

void writeV2(String path) {
  final db = sqlite3.open(path);
  db.execute('''
CREATE TABLE "user_marks" ("title_id" INTEGER NOT NULL, "type" TEXT NOT NULL, "watched" INTEGER NOT NULL DEFAULT 0 CHECK ("watched" IN (0, 1)), "rating" INTEGER NULL, "not_interested" INTEGER NOT NULL DEFAULT 0 CHECK ("not_interested" IN (0, 1)), "watched_at" INTEGER NULL, "updated_at" INTEGER NULL, PRIMARY KEY ("title_id", "type"));
CREATE TABLE "app_state" ("key" TEXT NOT NULL, "value" TEXT NOT NULL, PRIMARY KEY ("key"));
PRAGMA user_version = 2;
''');
  for (final m in _v1Marks) {
    db.execute('INSERT INTO user_marks VALUES (?,?,?,?,?,NULL,NULL)', m);
  }
  db.close();
}

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('migration'));
  tearDown(() => dir.deleteSync(recursive: true));

  Future<void> check(String userFile, int expectedMarks) async {
    final db = openDb(dir, userFile: userFile);
    final marks = await db.select(db.userMarks).get();
    expect(marks.length, expectedMarks);

    final raw = await db.customSelect('PRAGMA user_version').getSingle();
    expect(raw.read<int>('user_version'), 3);
    final tables = await db
        .customSelect("SELECT name FROM main.sqlite_master WHERE type='table'")
        .get();
    final names = tables.map((r) => r.read<String>('name')).toSet();
    expect(names, containsAll(['user_marks', 'app_state']));
    expect(names, isNot(contains('titles')));
    expect(
      marks.every((m) => m.watchedAt == null && m.updatedAt == null),
      isTrue,
    );

    expect(
      marks.every((m) => !m.favorite && !m.watchlisted && m.review == null),
      isTrue,
    );

    final repo = TitleRepository(db);
    await repo.writeState('k', 'v');
    expect(await repo.readState('k'), 'v');
    await db.close();
  }

  test('v1 to v2 keeps every mark exactly', () async {
    final file = '${dir.path}/movies.sqlite';
    writeV1(file);
    await check(file, _v1Marks.length);

    final db = openDb(dir, userFile: file);
    addTearDown(db.close);
    final marks = {
      for (final m in await db.select(db.userMarks).get())
        (m.titleId, m.type): [
          m.watched ? 1 : 0,
          m.rating,
          m.notInterested ? 1 : 0,
        ],
    };
    for (final m in _v1Marks) {
      expect(marks[(m[0], m[1])], [m[2], m[3], m[4]]);
    }
  });

  test('v2 to v3 keeps every mark exactly', () async {
    final file = '${dir.path}/v2.sqlite';
    writeV2(file);
    await check(file, _v1Marks.length);

    final db = openDb(dir, userFile: file);
    addTearDown(db.close);
    final marks = {
      for (final m in await db.select(db.userMarks).get())
        (m.titleId, m.type): [
          m.watched ? 1 : 0,
          m.rating,
          m.notInterested ? 1 : 0,
        ],
    };
    for (final m in _v1Marks) {
      expect(marks[(m[0], m[1])], [m[2], m[3], m[4]]);
    }
  });

  final realPath = Platform.environment['V1_MOVIES_DB'];
  final hasReal = realPath != null && File(realPath).existsSync();
  test('a copy of a real v1 file keeps all its marks', () async {
    final file = '${dir.path}/real.sqlite';
    File(realPath!).copySync(file);
    final before = sqlite3.open(file).select('SELECT * FROM user_marks');
    await check(file, before.length);
  }, skip: hasReal ? false : 'set V1_MOVIES_DB to a v1 sqlite file');
}
