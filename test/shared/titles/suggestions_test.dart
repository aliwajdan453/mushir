import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:movies_app/core/database/app_database.dart';
import 'package:movies_app/modules/ask_ai/models/ask_ai_prompt.dart';
import 'package:movies_app/modules/ask_ai/models/ask_filters.dart';
import 'package:movies_app/modules/ask_ai/repo/candidate_finder.dart';
import 'package:movies_app/shared/titles/models/suggestion_query.dart';
import 'package:movies_app/shared/titles/models/title_match.dart';
import 'package:movies_app/shared/titles/repo/title_repository.dart';
import 'package:sqlite3/sqlite3.dart';

import '../../support/test_catalog.dart';

// Movies 64..120 have 200+ votes; even ids are genre 28, odd are 18.
void main() {
  late Directory dir;
  late AppDatabase db;
  late TitleRepository repo;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('suggest');
    final path = '${dir.path}/catalog.db';
    createCatalog(path);
    final raw = sqlite3.open(path);
    raw.execute(
      "UPDATE titles SET runtime = 90 WHERE type='movie' AND id % 3 = 0",
    );
    raw.execute(
      "UPDATE titles SET runtime = 130 WHERE type='movie' AND id % 3 = 1",
    );
    raw.execute("UPDATE titles SET original_language = 'ko' WHERE id % 5 = 0");
    raw.execute(
      "UPDATE titles SET vote_count = 500 WHERE type = 'tv' AND id > 40",
    );
    raw.close();
    db = openDb(dir);
    repo = TitleRepository(db);
  });
  tearDown(() async {
    await db.close();
    dir.deleteSync(recursive: true);
  });

  Future<List<int>> ids(SuggestionQuery q, {int limit = 120}) async => [
    for (final t in await repo.suggestionCandidates(q, limit: limit)) t.id,
  ];

  test('popular titles with 200 votes and a poster, best first', () async {
    final found = await ids(const SuggestionQuery(type: 'movie'));
    expect(found.first, 64);
    expect(found.length, 50);
    expect(found, isNot(contains(99)));
    expect(found, isNot(contains(12)));
    expect(found, orderedEquals([...found]..sort()));
  });

  test('a genre, two genres and an excluded genre', () async {
    final action = await ids(
      const SuggestionQuery(
        type: 'movie',
        genreGroups: [
          [28],
        ],
      ),
    );
    expect(action.every((i) => i.isEven), isTrue);
    expect(
      await ids(
        const SuggestionQuery(
          type: 'movie',
          genreGroups: [
            [28],
            [18],
          ],
        ),
      ),
      isEmpty,
    );
    expect(
      await ids(
        const SuggestionQuery(
          type: 'movie',
          genreGroups: [
            [28, 18],
          ],
        ),
      ),
      hasLength(50),
    );
    final calm = await ids(
      const SuggestionQuery(type: 'movie', excludedGenres: [28]),
    );
    expect(calm.every((i) => i.isOdd), isTrue);
  });

  test('year, length and language', () async {
    final years = await repo.suggestionCandidates(
      const SuggestionQuery(type: 'movie', yearFrom: 2020, yearTo: 2024),
    );
    expect(years, isNotEmpty);
    expect(years.every((t) => t.year! >= 2020 && t.year! <= 2024), isTrue);
    final short = await ids(
      const SuggestionQuery(type: 'movie', maxRuntime: 100),
    );
    expect(short, isNotEmpty);
    expect(short.every((i) => i % 3 == 0), isTrue);
    final korean = await ids(
      const SuggestionQuery(type: 'movie', language: 'ko'),
    );
    expect(korean.every((i) => i % 5 == 0), isTrue);
  });

  test('exclusions: given ids and every kind of mark', () async {
    await repo.setWatched(64, 'movie', true);
    await repo.setNotInterested(65, 'movie', true);
    await repo.setWatchlisted(66, 'movie', true);
    await repo.setFavorite(67, 'movie', true);
    final found = await ids(
      const SuggestionQuery(type: 'movie', exclude: {68}),
    );
    expect(found.take(3), [66, 69, 70]);
    expect(found.toSet().intersection({64, 65, 67, 68}), isEmpty);
  });

  test('a watchlisted title can be suggested, other marks cannot', () async {
    await repo.setWatchlisted(64, 'movie', true);
    await repo.setWatched(65, 'movie', true);
    await repo.setWatchlisted(66, 'movie', true);
    await repo.setFavorite(66, 'movie', true);
    final found = await ids(const SuggestionQuery(type: 'movie'));
    expect(found, contains(64));
    expect(found, isNot(contains(65)));
    expect(found, isNot(contains(66)));
  });

  test(
    'taste: a favorite seeds without being watched, and weighs double',
    () async {
      await repo.setFavorite(2, 'movie', true);
      expect((await ids(const SuggestionQuery(type: 'movie'))).take(2), [
        11,
        20,
      ]);
      // Movie 1 watched unrated adds a plain-weight seed linking 10, 11 and 13.
      await repo.setWatched(1, 'movie', true);
      expect((await ids(const SuggestionQuery(type: 'movie'))).take(4), [
        11,
        20,
        10,
        13,
      ]);
    },
  );

  test('taste: a 5-star seed outweighs a plain watched one', () async {
    await repo.setWatched(1, 'movie', true);
    expect((await ids(const SuggestionQuery(type: 'movie'))).take(3), [
      10,
      11,
      13,
    ]);
    await repo.setRating(2, 'movie', 5);
    expect((await ids(const SuggestionQuery(type: 'movie'))).take(3), [
      11,
      20,
      10,
    ]);
  });

  test('taste: a favorite rated 2 or less is no seed', () async {
    await repo.setFavorite(2, 'movie', true);
    await repo.setRating(2, 'movie', 2);
    final found = await ids(const SuggestionQuery(type: 'movie'));
    expect(found, isNot(contains(20)));
    expect(found.first, 64);
  });

  test('a person matches cast or directors, whole name, any case', () async {
    final raw = sqlite3.open('${dir.path}/catalog.db');
    raw.execute(
      "UPDATE titles SET cast_names = 'Tom Hanks, Meg Ryan' "
      "WHERE type='movie' AND id IN (70, 71)",
    );
    raw.execute(
      "UPDATE titles SET directors = 'Christopher Nolan' "
      "WHERE type='movie' AND id = 72",
    );
    raw.execute(
      "UPDATE titles SET cast_names = 'Tom Hanksley' "
      "WHERE type='movie' AND id = 73",
    );
    raw.execute("INSERT INTO titles_fts(titles_fts) VALUES('rebuild')");
    raw.close();
    Future<List<int>> by(String person) =>
        ids(SuggestionQuery(type: 'movie', person: person));
    expect(await by('tom hanks'), [70, 71]);
    expect(await by('TOM HANKS'), [70, 71]);
    expect(await by('Christopher Nolan'), [72]);
    expect(await by('Hanks'), [70, 71]);
    expect(await by('Tom'), [70, 71, 73]);
    expect(await by('Nobody Atall'), isEmpty);
    expect(await by('x" OR title:*'), isEmpty);
    expect(await repo.hasPerson('Tom Hanks'), isTrue);
    expect(await repo.hasPerson('christopher nolan'), isTrue);
    expect(await repo.hasPerson('Nobody Atall'), isFalse);
    expect(await repo.hasPerson('"* ()'), isFalse);
    final one = await repo.suggestionCandidates(
      const SuggestionQuery(type: 'movie', person: 'Tom Hanks'),
    );
    expect(one.first.cast, ['Tom Hanks', 'Meg Ryan']);
  });

  test('keywords match any of them, binding the text safely', () async {
    final raw = sqlite3.open('${dir.path}/catalog.db');
    raw.execute(
      "UPDATE titles SET keywords = 'ghost, haunted house' "
      "WHERE type='tv' AND id = 45",
    );
    raw.execute(
      "UPDATE titles SET keywords = 'zombie' WHERE type='tv' AND id = 46",
    );
    raw.execute(
      "UPDATE titles SET keywords = '100% real' WHERE type='tv' AND id = 47",
    );
    raw.close();
    Future<List<int>> tv(List<String> words) =>
        ids(SuggestionQuery(type: 'tv', keywords: words));
    expect(await tv(['ghost']), [45]);
    expect(await tv(['GHOST', 'zombie']), [45, 46]);
    expect(await tv(['100%']), [47]);
    expect(await tv(['%']), [47]);
    expect(await tv(["x' OR 1=1 --"]), isEmpty);
    final found = await repo.suggestionCandidates(
      const SuggestionQuery(type: 'tv', keywords: ['ghost']),
    );
    expect(found.single.keywords, ['ghost', 'haunted house']);
    expect(found.single.directors, ['Director 45']);
  });

  test('excluded keywords match a whole keyword, in every kind of query', () async {
    final raw = sqlite3.open('${dir.path}/catalog.db');
    raw.execute(
      "UPDATE titles SET keywords = 'slasher, gore' WHERE type='tv' AND id = 45",
    );
    raw.execute(
      "UPDATE titles SET keywords = 'blood and gore' WHERE type='tv' AND id = 46",
    );
    raw.execute(
      "UPDATE titles SET keywords = 'police brutality, clownfish' "
      "WHERE type='tv' AND id = 47",
    );
    raw.execute(
      "UPDATE titles SET keywords = 'gore galore' WHERE type='tv' AND id = 48",
    );
    raw.close();
    const words = ['gore', 'blood and gore'];
    final all = await ids(const SuggestionQuery(type: 'tv'));
    final left = await ids(
      const SuggestionQuery(type: 'tv', excludedKeywords: words),
    );
    expect(all, containsAll([45, 46, 47, 48]));
    expect(left, isNot(contains(45)));
    expect(left, isNot(contains(46)));
    expect(left, containsAll([47, 48]));
    expect(
      await ids(const SuggestionQuery(type: 'tv', excludedKeywords: ['clown'])),
      contains(47),
    );
    final anchored = await ids(
      const SuggestionQuery(
        type: 'tv',
        excludedKeywords: words,
        relatedTo: (id: 44, type: 'tv'),
      ),
    );
    expect(anchored, isNot(contains(45)));
    expect(anchored, isNot(contains(46)));
  });

  test('suggestions carry keywords, cast and directors', () async {
    final found = await repo.suggestionCandidates(
      const SuggestionQuery(type: 'movie'),
    );
    expect(found.first.cast, ['Actor 64', 'Someone']);
    expect(found.first.directors, ['Director 64']);
  });

  test('liked and reviewed reads', () async {
    await repo.setRating(64, 'movie', 4);
    await repo.setRating(65, 'movie', 5);
    await repo.setRating(66, 'movie', 3);
    await repo.setFavorite(67, 'movie', true);
    await repo.setFavorite(68, 'movie', true);
    await repo.setRating(68, 'movie', 4);
    await repo.rateAndReview(70, 'movie', rating: 2, review: 'Too gory');
    await repo.rateAndReview(73, 'movie', rating: 5, review: 'Loved it');
    await repo.rateAndReview(72, 'movie', rating: 3, review: '  ');
    await repo.setFavorite(69, 'movie', true);
    await repo.setRating(69, 'movie', 2);
    // Marks are stamped in whole seconds, so order them by id explicitly.
    await db.customStatement('UPDATE user_marks SET updated_at = title_id');
    final liked = await repo.likedTitles();
    expect([for (final t in liked) t.id], [68, 67, 73, 65, 64]);
    expect(await repo.likedTitles(limit: 2), hasLength(2));
    final reviewed = await repo.reviewedTitles();
    expect([for (final t in reviewed) t.id], [73, 70]);
    expect(await repo.reviewedTitles(limit: 1), hasLength(1));
  });

  test('taste: titles related to liked ones come first', () async {
    await repo.setRating(1, 'movie', 5);
    await repo.setWatched(1, 'movie', true);
    final found = await ids(const SuggestionQuery(type: 'movie'));
    expect(found.take(3), [10, 11, 13]);
    expect(found, isNot(contains(12)));
    expect(found, contains(64));
  });

  test('titles related to a disliked one never appear', () async {
    await repo.setRating(4, 'movie', 1);
    await repo.setWatched(4, 'movie', true);
    expect(
      await ids(const SuggestionQuery(type: 'movie')),
      isNot(contains(10)),
    );
  });

  test('like X: direct titles, then titles related to them', () async {
    final raw = sqlite3.open('${dir.path}/catalog.db');
    // 71 is linked from two direct titles; 70 shares no genre with movie 1.
    var position = 10;
    for (final (from, to) in [
      (10, 71),
      (11, 71),
      (13, 73),
      (10, 75),
      (10, 77),
      (11, 79),
      (13, 81),
      (10, 83),
      (10, 70),
    ]) {
      raw.execute(
        "INSERT INTO related VALUES ($from, 'movie', 'recommendation', "
        '${position++}, $to, 1)',
      );
    }
    raw.close();
    final found = await ids(
      const SuggestionQuery(type: 'movie', relatedTo: (id: 1, type: 'movie')),
    );
    expect(found.take(3), [10, 11, 13]);
    expect(found[3], 71);
    expect(found.toSet().containsAll({73, 75, 77, 79, 81, 83}), isTrue);
    expect(found, isNot(contains(70)));
    expect(found, isNot(contains(1)));
    expect(found, hasLength(10));
  });

  test(
    'like X with few results only adds popular titles of its genre',
    () async {
      final found = await ids(
        const SuggestionQuery(type: 'movie', relatedTo: (id: 1, type: 'movie')),
      );
      expect(found.take(3), [10, 11, 13]);
      expect(found, isNot(contains(1)));
      expect(found.skip(3), isNotEmpty);
      expect(found.skip(3).every((i) => i.isOdd && i >= 64), isTrue);
      final other = await ids(
        const SuggestionQuery(type: 'movie', relatedTo: (id: 2, type: 'movie')),
      );
      expect(other.first, 11);
      expect(other, contains(20));
      expect(other.skip(2).every((i) => i.isEven && i >= 64), isTrue);
    },
  );

  test('filters still apply to related titles', () async {
    final found = await ids(
      const SuggestionQuery(
        type: 'movie',
        relatedTo: (id: 1, type: 'movie'),
        genreGroups: [
          [28],
        ],
      ),
    );
    expect(found, [10]);
  });

  test('without an anchor popular titles only top up to 50', () async {
    expect(await ids(const SuggestionQuery(type: 'movie')), hasLength(50));
  });

  test('findMany keeps the order and the kind', () async {
    final found = await repo.findMany([
      (id: 5, type: 'tv'),
      (id: 5, type: 'movie'),
      (id: 9999, type: 'movie'),
    ]);
    expect([for (final t in found) '${t.type}${t.id}'], ['tv5', 'movie5']);
    expect(await repo.findMany(const []), isEmpty);
  });

  void link(List<(int, int, int)> rows) {
    final raw = sqlite3.open('${dir.path}/catalog.db');
    for (final (from, pos, to) in rows) {
      raw.execute(
        "INSERT INTO related VALUES ($from, 'movie', 'recommendation', $pos, "
        '$to, 1)',
      );
    }
    raw.close();
  }

  test('taste: a title many others link to is damped by its links', () async {
    // 80 and 81 are both linked from the watched 5; 80 from 20 more titles.
    link([(5, 0, 80), (5, 1, 81), for (var i = 90; i < 110; i++) (i, 0, 80)]);
    await repo.setWatched(5, 'movie', true);
    final found = await ids(const SuggestionQuery(type: 'movie'));
    expect(found.take(2), [81, 80]);
  });

  test('because: the liked title that pulled it in most, never a 3', () async {
    link([(5, 0, 80), (8, 1, 80), (10, 0, 80), (9, 0, 80)]);
    await repo.setWatched(5, 'movie', true);
    await repo.setRating(8, 'movie', 5);
    await repo.setFavorite(10, 'movie', true);
    await repo.setRating(10, 'movie', 3);
    await repo.setRating(9, 'movie', 2);
    expect(await repo.becauseFor('movie', [80]), {80: 'Movie 8'});
    expect(await repo.becauseFor('movie', [80], genres: {18}), {80: 'Movie 5'});
    expect(await repo.becauseFor('movie', [64, 65]), isEmpty);
    expect(await repo.becauseFor('movie', const []), isEmpty);
  });

  test('profile: counts genres, decades and people, no dislikes', () async {
    expect((await repo.tasteProfile()).isEmpty, isTrue);
    final raw = sqlite3.open('${dir.path}/catalog.db');
    raw.execute(
      "UPDATE titles SET cast_names = 'Tom Hanks' "
      "WHERE type='movie' AND id BETWEEN 64 AND 68",
    );
    raw.execute(
      "UPDATE titles SET cast_names = 'Ann Lee' "
      "WHERE type='movie' AND id IN (69, 70, 71)",
    );
    raw.close();
    for (var id = 64; id <= 75; id++) {
      await repo.setWatched(id, 'movie', true);
    }
    await repo.setRating(66, 'movie', 2);
    await repo.setNotInterested(100, 'movie', true);
    final taste = await repo.tasteProfile();
    expect(taste.movie.titles, 11);
    expect(taste.movie.genreIds, [18, 28]);
    expect(taste.movie.decades, [2010, 2020]);
    expect(taste.movie.people, ['Someone', 'Tom Hanks']);
    expect(taste.tv.isEmpty, isTrue);
  });

  // 20 liked titles over genres 28, 18, 12 and 16, from the 2010s, English;
  // 3 liked of genre 35 from 2005.
  Future<void> likeSome({int rejected27 = 30, int rejected35 = 15}) async {
    final raw = sqlite3.open('${dir.path}/catalog.db');
    void set(String column, String value, int from, int to) => raw.execute(
      "UPDATE titles SET $column = $value WHERE type='movie' "
      'AND id BETWEEN $from AND $to',
    );
    for (final (from, to, genre) in [
      (71, 76, 28),
      (77, 82, 18),
      (83, 86, 12),
      (87, 90, 16),
      (91, 93, 35),
      (1, 15, 35),
      (20, 49, 27),
      (100, 110, 27),
    ]) {
      set('genre_ids', "'[$genre]'", from, to);
    }
    set('original_language', "'en'", 1, 120);
    set('original_language', "'fr'", 20, 49);
    set('year', '2015', 71, 90);
    set('year', '2005', 91, 93);
    set('year', '2005', 1, 15);
    set('year', '1985', 20, 49);
    raw.close();
    for (var id = 71; id <= 93; id++) {
      await repo.setWatched(id, 'movie', true);
    }
    for (var id = 100; id <= 110; id++) {
      await repo.setRating(id, 'movie', 3);
    }
    for (var i = 0; i < rejected35; i++) {
      await repo.setNotInterested(1 + i, 'movie', true);
    }
    for (var i = 0; i < rejected27; i++) {
      final id = 20 + i;
      i < 10
          ? await repo.setRating(id, 'movie', 2)
          : await repo.setNotInterested(id, 'movie', true);
    }
  }

  test(
    'profile: a clearly rejected genre, decade and language are avoided',
    () async {
      await likeSome();
      final taste = (await repo.tasteProfile()).movie;
      expect(taste.titles, 23);
      expect(taste.genreIds, [18, 28, 12, 16]);
      expect(taste.avoidGenreIds, [27]);
      expect(taste.avoidDecades, [1980]);
      expect(taste.avoidLanguages, ['fr']);
    },
  );

  test(
    'profile: a genre both watched and rejected a lot is not avoided',
    () async {
      await likeSome();
      final taste = (await repo.tasteProfile()).movie;
      // 35: 15 rejected but 3 liked, a share above a third of the overall one.
      expect(taste.avoidGenreIds, isNot(contains(35)));
      expect(taste.avoidDecades, isNot(contains(2000)));
      expect(taste.avoidLanguages, isNot(contains('en')));
    },
  );

  test('profile: avoids need 30 rejected in all and 15 per entry', () async {
    await likeSome(rejected27: 20, rejected35: 0);
    final few = (await repo.tasteProfile()).movie;
    expect(few.avoidGenreIds, isEmpty);
    expect(few.avoidDecades, isEmpty);
    expect(few.avoidLanguages, isEmpty);
  });

  test('profile: an entry under 15 rejected is not listed', () async {
    await likeSome(rejected27: 14, rejected35: 16);
    final taste = (await repo.tasteProfile()).movie;
    expect(taste.avoidGenreIds, isEmpty);
    expect(taste.avoidLanguages, isEmpty);
  });

  test('profile: no avoids without ten liked titles', () async {
    for (var id = 20; id < 60; id++) {
      await repo.setNotInterested(id, 'movie', true);
    }
    for (var id = 71; id < 76; id++) {
      await repo.setWatched(id, 'movie', true);
    }
    expect((await repo.tasteProfile()).movie.avoidGenreIds, isEmpty);
    expect((await repo.tasteProfile()).movie.isEmpty, isTrue);
  });

  test('profile: under ten titles of a kind stays empty', () async {
    for (var id = 64; id < 73; id++) {
      await repo.setWatched(id, 'movie', true);
    }
    expect((await repo.tasteProfile()).movie.isEmpty, isTrue);
  });

  group('finder', () {
    test('offers the best 30 in rank order, none of them suggested', () async {
      final finder = CandidateFinder(repo);
      final a = await finder.find(
        kind: AskKind.movie,
        filters: AskFilters.none,
        suggested: const {},
      );
      expect(a.titles, hasLength(30));
      expect(
        [for (final t in a.titles) t.id],
        [for (var i = 64; i < 94; i++) i],
      );
      final named = {
        for (final t in a.titles.take(10)) (id: t.id, type: t.type),
      };
      final b = await finder.find(
        kind: AskKind.movie,
        filters: AskFilters.none,
        suggested: named,
      );
      expect(
        b.titles.where((t) => named.contains((id: t.id, type: t.type))),
        isEmpty,
      );
      expect(b.titles, hasLength(30));
      expect(b.titles.first.id, 74);
      final few = await finder.find(
        kind: AskKind.movie,
        filters: AskFilters.none,
        suggested: const {},
        limit: 5,
      );
      expect(few.titles, hasLength(5));
    });

    test(
      'relaxes length, year, language, second genre; never the kind',
      () async {
        final finder = CandidateFinder(repo);
        const strict = AskFilters(
          genres: ['action', 'drama'],
          excluded: ['horror'],
          yearFrom: 2020,
          yearTo: 2020,
          maxRuntime: 99,
          language: 'ko',
        );
        final found = await finder.find(
          kind: AskKind.movie,
          filters: strict,
          suggested: const {},
        );
        expect(found.titles, isNotEmpty);
        expect(found.titles.every((t) => t.type == 'movie'), isTrue);
        expect(found.titles.every((t) => t.id.isEven), isTrue);
        expect(found.relaxed, ['second genre']);
      },
    );

    test('both kinds are mixed when the kind is open', () async {
      final finder = CandidateFinder(repo);
      final found = await finder.find(
        kind: AskKind.any,
        filters: AskFilters.none,
        suggested: const {},
      );
      expect({for (final t in found.titles) t.type}, {'movie', 'tv'});
    });

    test(
      'like X anchors on the catalog title, an unknown one is ignored',
      () async {
        final finder = CandidateFinder(repo);
        final likeKnown = await finder.find(
          kind: AskKind.movie,
          filters: const AskFilters(like: 'Movie 1'),
          suggested: const {},
        );
        expect(likeKnown.titles.map((t) => t.id), isNot(contains(1)));
        expect(likeKnown.anchor?.id, 1);
        expect(likeKnown.likeNotFound, isFalse);
        expect(
          likeKnown.titles.map((t) => t.id).toSet().intersection({10, 11, 13}),
          isNotEmpty,
        );
        final unknown = await finder.find(
          kind: AskKind.movie,
          filters: const AskFilters(like: 'No Such Film'),
          suggested: const {},
        );
        expect(unknown.titles, hasLength(30));
        expect(unknown.likeNotFound, isTrue);
        expect(unknown.anchor, isNull);
      },
    );

    test('the longest phrase that is a title wins', () async {
      final raw = sqlite3.open('${dir.path}/catalog.db');
      raw.execute(
        "UPDATE titles SET title = 'Lost in Translation' "
        "WHERE type='movie' AND id = 1",
      );
      raw.execute(
        "UPDATE titles SET title = 'Lost' WHERE type='movie' AND id=2",
      );
      raw.execute("INSERT INTO titles_fts(titles_fts) VALUES('rebuild')");
      raw.close();
      final finder = CandidateFinder(repo);
      Future<CandidateResult> like(String text) => finder.find(
        kind: AskKind.movie,
        filters: AskFilters(like: text),
        suggested: const {},
      );
      expect((await like('Lost in Translation')).anchor?.id, 1);
      expect((await like('Lost in Translation from 2003')).anchor?.id, 1);
      expect((await like('Lost')).anchor?.id, 2);
    });

    test('keywords are relaxed first and reported', () async {
      final raw = sqlite3.open('${dir.path}/catalog.db');
      raw.execute(
        "UPDATE titles SET keywords = 'zombie' WHERE type='tv' AND id = 46",
      );
      raw.close();
      final found = await CandidateFinder(repo).find(
        kind: AskKind.tv,
        filters: const AskFilters(keywords: ['zombie'], maxRuntime: 90),
        suggested: const {},
      );
      expect(found.relaxed, ['keywords']);
      expect(found.titles.length, greaterThan(1));
    });

    test('a show search skips the length rule without reporting it', () async {
      final found = await CandidateFinder(repo).find(
        kind: AskKind.tv,
        filters: const AskFilters(maxRuntime: 90, keywords: ['nothing']),
        suggested: const {},
      );
      expect(found.relaxed, ['keywords']);
    });

    test(
      'an unknown person is dropped and reported, a known one stays',
      () async {
        final raw = sqlite3.open('${dir.path}/catalog.db');
        raw.execute(
          "UPDATE titles SET cast_names = 'Tom Hanks' "
          "WHERE type='movie' AND id IN (70, 71)",
        );
        raw.execute("INSERT INTO titles_fts(titles_fts) VALUES('rebuild')");
        raw.close();
        final finder = CandidateFinder(repo);
        final known = await finder.find(
          kind: AskKind.movie,
          filters: const AskFilters(person: 'Tom Hanks', maxRuntime: 50),
          suggested: const {},
        );
        expect({for (final t in known.titles) t.id}, {70, 71});
        expect(known.unknownPerson, isNull);
        expect(known.relaxed, ['length']);
        final unknown = await finder.find(
          kind: AskKind.movie,
          filters: const AskFilters(person: 'Marvel'),
          suggested: const {},
        );
        expect(unknown.unknownPerson, 'Marvel');
        expect(unknown.titles, hasLength(30));
      },
    );

    test(
      'exact titles come first and are kept; relaxing adds only more',
      () async {
        final found = await CandidateFinder(repo).find(
          kind: AskKind.movie,
          filters: const AskFilters(genres: ['action'], maxRuntime: 99),
          suggested: const {},
        );
        expect(found.relaxed, ['length']);
        expect(found.exactCount, greaterThan(0));
        expect(found.exactCount, lessThan(found.titles.length));
        final exact = found.titles.take(found.exactCount);
        expect(exact.every((t) => t.id % 6 == 0), isTrue);
        expect(
          found.titles.skip(found.exactCount).every((t) => t.id % 6 != 0),
          isTrue,
        );
      },
    );

    test('with a person, five exact titles are enough', () async {
      final raw = sqlite3.open('${dir.path}/catalog.db');
      raw.execute(
        "UPDATE titles SET cast_names = 'Tom Hanks' "
        "WHERE type='movie' AND id BETWEEN 70 AND 75",
      );
      raw.execute("INSERT INTO titles_fts(titles_fts) VALUES('rebuild')");
      raw.close();
      final found = await CandidateFinder(repo).find(
        kind: AskKind.movie,
        filters: const AskFilters(person: 'Tom Hanks', yearFrom: 2020),
        suggested: const {},
      );
      expect(found.relaxed, isEmpty);
      expect(found.exactCount, 5);
      expect({for (final t in found.titles) t.id}, {70, 71, 72, 73, 74});
    });

    test('a shared name anchors on the most voted; shortening keeps the kind', () async {
      final raw = sqlite3.open('${dir.path}/catalog.db');
      raw.execute(
        "UPDATE titles SET title = 'Beauty and the Beast' "
        "WHERE type='movie' AND id IN (1, 2)",
      );
      raw.execute(
        "UPDATE titles SET title = 'Beauty' WHERE type='tv' AND id=3",
      );
      raw.execute("INSERT INTO titles_fts(titles_fts) VALUES('rebuild')");
      raw.close();
      Future<CandidateResult> like(String text, String kind) =>
          CandidateFinder(repo).find(
            kind: kind,
            filters: AskFilters(like: text),
            suggested: const {},
          );
      expect((await like('Beauty and the Beast', AskKind.movie)).anchor?.id, 2);
      expect((await like('Beauty and the Beast', AskKind.any)).anchor?.id, 2);
      // "Beauty" is a show: only a full phrase may cross kinds.
      final movie = await like('Beauty and Co', AskKind.movie);
      expect(movie.anchor, isNull);
      expect(movie.likeNotFound, isTrue);
      expect((await like('Beauty and Co', AskKind.tv)).anchor?.id, 3);
      // Only a connector starts a cut: "Beauty Pageant" never becomes "Beauty".
      expect((await like('Beauty Pageant', AskKind.tv)).anchor, isNull);
    });

    test('matchTitles: a shared name is refused unless mostVoted', () async {
      final raw = sqlite3.open('${dir.path}/catalog.db');
      raw.execute(
        "UPDATE titles SET title = 'Dune' WHERE type='movie' AND id IN (1, 2)",
      );
      raw.execute("UPDATE titles SET title = 'Dune' WHERE type='tv' AND id=3");
      raw.execute("INSERT INTO titles_fts(titles_fts) VALUES('rebuild')");
      raw.close();
      const q = [TitleMatchQuery(key: 'a', title: 'Dune')];
      expect(await repo.matchTitles(q), isEmpty);
      expect((await repo.matchTitles(q, mostVoted: true))['a']?.id, 3);
      final movie = await repo.matchTitles(
        q,
        preferType: 'movie',
        mostVoted: true,
      );
      expect(movie['a']?.id, 2);
    });

    test('a search names the liked title behind each taste pick', () async {
      link([(5, 0, 80), (8, 1, 80)]);
      await repo.setWatched(5, 'movie', true);
      await repo.setRating(8, 'movie', 5);
      final found = await CandidateFinder(repo).find(
        kind: AskKind.movie,
        filters: const AskFilters(genres: ['action']),
        suggested: const {},
      );
      expect(found.because[(id: 80, type: 'movie')], 'Movie 8');
      expect(found.because[(id: 64, type: 'movie')], isNull);
      expect(found.titles.first.id, 80);
      final anchored = await CandidateFinder(repo).find(
        kind: AskKind.movie,
        filters: const AskFilters(like: 'Movie 1'),
        suggested: const {},
      );
      expect(anchored.because, isEmpty);
      expect([for (final t in anchored.titles.take(3)) t.id], [10, 11, 13]);
    });
  });
}
