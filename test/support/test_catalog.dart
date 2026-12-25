import 'dart:io';

import 'package:drift/native.dart';
import 'package:movies_app/core/database/app_database.dart';
import 'package:sqlite3/sqlite3.dart';

/// Builds a small catalog with the real schema: movies 1..120, shows 1..60
/// (ids overlap on purpose), popularity falling with id.
///
/// Related links: movie 1 -> recommends 10, 11, 12 and is similar to 13.
/// Movie 2 -> recommends 11, 20. Movie 3 -> recommends 12.
void createCatalog(String path) {
  final db = sqlite3.open(path);
  db.execute('''
CREATE TABLE titles(
 id INTEGER NOT NULL, type TEXT NOT NULL,
 title TEXT NOT NULL, original_title TEXT, overview TEXT NOT NULL DEFAULT '', tagline TEXT,
 release_date TEXT, year INTEGER, runtime INTEGER, seasons INTEGER, episodes INTEGER, status TEXT,
 original_language TEXT NOT NULL, countries TEXT NOT NULL DEFAULT '',
 genre_ids TEXT NOT NULL DEFAULT '[]',
 keywords TEXT NOT NULL DEFAULT '', cast_names TEXT NOT NULL DEFAULT '', directors TEXT NOT NULL DEFAULT '',
 poster_path TEXT, backdrop_path TEXT, trailer_key TEXT,
 vote_average REAL NOT NULL, vote_count INTEGER NOT NULL, popularity REAL NOT NULL, score REAL NOT NULL,
 PRIMARY KEY(id, type));
CREATE INDEX idx_titles_popularity ON titles(type, popularity DESC);
CREATE INDEX idx_titles_score ON titles(type, score DESC);
CREATE INDEX idx_titles_votes ON titles(type, vote_count DESC);
CREATE INDEX idx_titles_year ON titles(type, year);
CREATE TABLE title_genres(type TEXT NOT NULL, genre_id INTEGER NOT NULL, title_id INTEGER NOT NULL,
 PRIMARY KEY(type, genre_id, title_id)) WITHOUT ROWID;
CREATE TABLE related(title_id INTEGER NOT NULL, type TEXT NOT NULL, source TEXT NOT NULL,
 position INTEGER NOT NULL, related_id INTEGER NOT NULL, in_catalog INTEGER NOT NULL,
 PRIMARY KEY(title_id, type, source, position)) WITHOUT ROWID;
CREATE TABLE external_titles(id INTEGER NOT NULL, type TEXT NOT NULL, title TEXT NOT NULL,
 original_title TEXT, release_date TEXT, year INTEGER, vote_average REAL, vote_count INTEGER,
 PRIMARY KEY(id, type)) WITHOUT ROWID;
CREATE TABLE meta(key TEXT PRIMARY KEY, value TEXT NOT NULL);
CREATE VIRTUAL TABLE titles_fts USING fts5(title, original_title, cast_names, directors,
 content='titles', content_rowid='rowid', tokenize='unicode61 remove_diacritics 2', prefix='2 3');
PRAGMA user_version=1;
''');
  final insert = db.prepare(
    'INSERT INTO titles(id,type,title,original_title,overview,release_date,year, '
    'original_language,genre_ids,cast_names,directors,poster_path,vote_average, '
    'vote_count,popularity,score) VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)',
  );
  final genre = db.prepare('INSERT INTO title_genres VALUES (?,?,?)');
  void add(String type, int id, String title, {String? poster = '/p.jpg'}) {
    final year = 2000 + id % 25;
    final genreId = id.isEven ? 28 : 18;
    insert.execute([
      id,
      type,
      title,
      title,
      'Overview $id',
      '$year-05-${(id % 27 + 1).toString().padLeft(2, '0')}',
      year,
      'en',
      '[$genreId]',
      'Actor $id, Someone',
      'Director $id',
      poster,
      5.0 + (id % 50) / 10,
      id == 99 ? 3 : 10 + id * 3,
      1000.0 - id,
      (id % 50) / 5,
    ]);
    genre.execute([type, genreId, id]);
  }

  for (var i = 1; i <= 120; i++) {
    add(
      'movie',
      i,
      i == 7 ? 'Shōgun Movie' : 'Movie $i',
      poster: i == 12 ? null : '/p.jpg',
    );
  }
  for (var i = 1; i <= 60; i++) {
    add('tv', i, i == 5 ? 'Shōgun' : 'Show $i');
  }
  final rel = db.prepare('INSERT INTO related VALUES (?,?,?,?,?,?)');
  void link(int from, String source, int pos, int to, {int inCatalog = 1}) =>
      rel.execute([from, 'movie', source, pos, to, inCatalog]);
  link(1, 'recommendation', 0, 10);
  link(1, 'recommendation', 1, 11);
  link(1, 'recommendation', 2, 12);
  link(1, 'similar', 0, 13);
  link(1, 'similar', 1, 10); // duplicate of a recommendation
  link(1, 'similar', 2, 9000, inCatalog: 0);
  link(2, 'recommendation', 0, 11);
  link(2, 'recommendation', 1, 20);
  link(3, 'recommendation', 0, 12);
  link(4, 'recommendation', 0, 10); // 4 will be disliked
  db.execute(
    "INSERT INTO external_titles VALUES (9000,'movie','Outsider',null,'2001-01-01',2001,6.5,10)",
  );
  db.execute("INSERT INTO titles_fts(titles_fts) VALUES('rebuild')");
  db.close();
}

AppDatabase openDb(Directory dir, {String? userFile}) {
  final catalog = '${dir.path}/catalog.db';
  if (!File(catalog).existsSync()) createCatalog(catalog);
  return AppDatabase(
    NativeDatabase(
      File(userFile ?? '${dir.path}/user.sqlite'),
      setup: (raw) => attachCatalog(raw, catalog),
    ),
  );
}
