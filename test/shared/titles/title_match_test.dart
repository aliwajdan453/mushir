import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:movies_app/core/database/app_database.dart';
import 'package:movies_app/shared/titles/models/title_match.dart';
import 'package:movies_app/shared/titles/repo/title_repository.dart';

import '../../support/test_catalog.dart';

MatchRow<String> row(
  String id,
  String title, {
  String type = 'movie',
  int? year,
  int votes = 10,
  String? original,
}) => MatchRow(
  value: id,
  type: type,
  title: title,
  originalTitle: original,
  year: year,
  votes: votes,
);

String? pick(
  String title,
  int? year,
  List<MatchRow<String>> rows, {
  String? prefer,
}) => pickTitleMatch(
  TitleMatchQuery(key: 'k', title: title, year: year),
  rows,
  preferType: prefer,
)?.value;

void main() {
  test('titles are normalised the same on both sides', () {
    expect(normalizeTitle('The Shōgun'), 'shogun');
    expect(normalizeTitle('Fast & Furious'), 'fast and furious');
    expect(normalizeTitle('Fast and Furious'), 'fast and furious');
    expect(normalizeTitle("Schindler's List"), 'schindlers list');
    expect(normalizeTitle('Dune: Part Two'), 'dune part two');
    expect(normalizeTitle('The'), 'the');
    expect(titleSearchWords("Schindler's List"), ['schindler', 's', 'list']);
    expect(titleSearchWords('Fast & Furious'), ['fast', 'furious']);
  });

  test('the year decides: exact, then off by one', () {
    final rows = [
      row('a', 'Heat', year: 1986),
      row('b', 'Heat', year: 1995),
      row('c', 'Heat', year: 1996),
    ];
    expect(pick('heat', 1995, rows), 'b');
    expect(pick('Heat', 1987, rows), 'a');
  });

  test('no year needs exactly one title', () {
    expect(pick('Heat', null, [row('a', 'Heat', year: 1995)]), 'a');
    final two = [
      row('a', 'Heat', year: 1995),
      row('b', 'Heat', type: 'tv', year: 2000),
    ];
    expect(pick('Heat', null, two), isNull);
    expect(pick('Heat', null, two, prefer: 'tv'), 'b');
  });

  test('several in the year prefer the kind, then the votes', () {
    final rows = [
      row('m', 'Dune', year: 2000, votes: 500),
      row('t', 'Dune', type: 'tv', year: 2000, votes: 5),
      row('m2', 'Dune', year: 2000, votes: 900),
    ];
    expect(pick('Dune', 2000, rows), 'm2');
    expect(pick('Dune', 2000, rows, prefer: 'tv'), 't');
  });

  test('a wrong year is accepted only for a lone or dominant title', () {
    expect(pick('The Matrix', 2016, [row('a', 'The Matrix', year: 1999)]), 'a');
    final rows = [
      row('a', 'Jurassic World', year: 2015, votes: 20000),
      row('b', 'Jurassic World', year: 1990, votes: 100),
    ];
    expect(pick('Jurassic World', 2022, rows), 'a');
    final close = [
      row('a', 'Jurassic World', year: 2015, votes: 2000),
      row('b', 'Jurassic World', year: 1990, votes: 1000),
    ];
    expect(pick('Jurassic World', 2022, close), isNull);
    final zero = [row('a', 'X', votes: 0), row('b', 'X', votes: 0)];
    expect(pick('X', 2020, zero), isNull);
  });

  test('the wrong year never crosses to another kind when one is asked', () {
    final rows = [row('a', 'Heat', year: 1995)];
    expect(pick('Heat', 2020, rows, prefer: 'tv'), isNull);
  });

  test('the original title also matches; near names never do', () {
    final rows = [row('a', 'Spirited Away', year: 2001, original: '千と千尋')];
    expect(pick('千と千尋', 2001, rows), 'a');
    expect(pick('Spirited', 2001, rows), isNull);
    expect(pick('Spirited Awa', 2001, rows), isNull);
  });

  group('against the catalog', () {
    late Directory dir;
    late AppDatabase db;
    late TitleRepository repo;

    setUp(() {
      dir = Directory.systemTemp.createTempSync('match');
      db = openDb(dir);
      repo = TitleRepository(db);
    });
    tearDown(() async {
      await db.close();
      dir.deleteSync(recursive: true);
    });

    Future<Map<String, int>> find(
      List<(String, int?)> asked, {
      String? prefer,
    }) async {
      final found = await repo.matchTitles([
        for (final (title, year) in asked)
          TitleMatchQuery(key: '$title|$year', title: title, year: year),
      ], preferType: prefer);
      return {for (final e in found.entries) e.key: e.value.id};
    }

    test('one query resolves several titles', () async {
      final found = await find([
        ('Movie 5', 2005),
        ('movie 6', 2007),
        ('Shogun', 2005),
        ('Show 9', null),
        ('Movi 5', 2005),
        ('Not a title', 2000),
      ], prefer: 'tv');
      expect(found, {
        'Movie 5|2005': 5,
        'movie 6|2007': 6,
        'Shogun|2005': 5,
        'Show 9|null': 9,
      });
    });

    test('a catalog title with a wrong year still resolves', () async {
      final found = await find([('Movie 5', 1999)]);
      expect(found, {'Movie 5|1999': 5});
    });

    test('a title of no words matches nothing', () async {
      expect(await find([('!!!', 2000), ('The', null)]), isEmpty);
    });
  });
}
