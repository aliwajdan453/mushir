import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:movies_app/core/database/app_database.dart';
import 'package:movies_app/modules/ask_ai/models/ask_ai_prompt.dart';
import 'package:movies_app/modules/ask_ai/models/ask_filters.dart';
import 'package:movies_app/modules/ask_ai/repo/candidate_finder.dart';
import 'package:movies_app/shared/titles/models/suggestion_query.dart';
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
    expect(found.take(3), [69, 70, 71]);
    expect(found.toSet().intersection({64, 65, 66, 67, 68}), isEmpty);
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

  group('finder', () {
    test(
      'offers at most 50, none of them suggested, and repeats differ',
      () async {
        final finder = CandidateFinder(repo);
        final a = await finder.find(
          kind: AskKind.movie,
          filters: AskFilters.none,
          suggested: const {},
          seed: 1,
        );
        expect(a, hasLength(50));
        final named = {for (final t in a.take(10)) (id: t.id, type: t.type)};
        final b = await finder.find(
          kind: AskKind.movie,
          filters: AskFilters.none,
          suggested: named,
          seed: 2,
        );
        expect(
          b.where((t) => named.contains((id: t.id, type: t.type))),
          isEmpty,
        );
        expect({for (final t in b) t.id}, isNot({for (final t in a) t.id}));
      },
    );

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
          seed: 1,
        );
        expect(found, isNotEmpty);
        expect(found.every((t) => t.type == 'movie'), isTrue);
        expect(found.every((t) => t.id.isEven), isTrue);
      },
    );

    test('both kinds are mixed when the kind is open', () async {
      final finder = CandidateFinder(repo);
      final found = await finder.find(
        kind: AskKind.any,
        filters: AskFilters.none,
        suggested: const {},
        seed: 1,
      );
      expect({for (final t in found) t.type}, {'movie', 'tv'});
    });

    test(
      'like X anchors on the catalog title, an unknown one is ignored',
      () async {
        final finder = CandidateFinder(repo);
        final likeKnown = await finder.find(
          kind: AskKind.movie,
          filters: const AskFilters(like: 'Movie 1'),
          suggested: const {},
          seed: 1,
        );
        expect(likeKnown.map((t) => t.id), isNot(contains(1)));
        expect(
          likeKnown.map((t) => t.id).toSet().intersection({10, 11, 13}),
          isNotEmpty,
        );
        final unknown = await finder.find(
          kind: AskKind.movie,
          filters: const AskFilters(like: 'No Such Film'),
          suggested: const {},
          seed: 1,
        );
        expect(unknown, hasLength(50));
      },
    );
  });
}
