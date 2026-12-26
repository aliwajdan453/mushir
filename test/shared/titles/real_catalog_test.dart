// Run with CATALOG_DB=/path/to/catalog.db; checks timing and query plans.
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movies_app/core/database/app_database.dart';
import 'package:movies_app/modules/ask_ai/models/ask_ai_prompt.dart';
import 'package:movies_app/modules/ask_ai/models/ask_filters.dart';
import 'package:movies_app/modules/ask_ai/repo/candidate_finder.dart';
import 'package:movies_app/shared/titles/models/browse_query.dart';
import 'package:movies_app/shared/titles/models/title_match.dart';
import 'package:movies_app/shared/titles/repo/title_repository.dart';

void main() {
  final path = Platform.environment['CATALOG_DB'];
  if (path == null) return;

  late Directory dir;
  late AppDatabase db;
  late TitleRepository repo;

  setUpAll(() {
    dir = Directory.systemTemp.createTempSync('real');
    db = AppDatabase(
      NativeDatabase(
        File('${dir.path}/user.sqlite'),
        setup: (raw) => attachCatalog(raw, path),
      ),
    );
    repo = TitleRepository(db);
  });
  tearDownAll(() async {
    await db.close();
    dir.deleteSync(recursive: true);
  });

  Future<int> timeMs(Future<Object?> Function() run) async {
    await run(); // warm the page cache
    final best = <int>[];
    for (var i = 0; i < 5; i++) {
      final sw = Stopwatch()..start();
      await run();
      best.add(sw.elapsedMilliseconds);
    }
    best.sort();
    return best[2];
  }

  Future<void> plan(String label, String sql, List<Variable> vars) async {
    final rows = await db
        .customSelect('EXPLAIN QUERY PLAN $sql', variables: vars)
        .get();
    final lines = rows.map((r) => r.read<String>('detail')).join('\n    ');
    // ignore: avoid_print
    print('PLAN $label\n    $lines');
    expect(lines, isNot(contains('SCAN t')), reason: label);
  }

  const queries = {
    'popular movies': BrowseQuery(type: 'movie'),
    'top rated shows': BrowseQuery(type: 'tv', sort: BrowseSort.topRated),
    'newest movies': BrowseQuery(type: 'movie', sort: BrowseSort.newest),
    'genre drama movies': BrowseQuery(type: 'movie', genreId: 18),
    'genre rare tv western': BrowseQuery(type: 'tv', genreId: 37),
    'genre + top rated': BrowseQuery(
      type: 'movie',
      genreId: 27,
      sort: BrowseSort.topRated,
    ),
    'search shogun': BrowseQuery(type: 'tv', query: 'shogun'),
    'search the': BrowseQuery(type: 'movie', query: 'the'),
    'search a': BrowseQuery(type: 'movie', query: 'a'),
    'search two words': BrowseQuery(type: 'movie', query: 'dark knight'),
    'search actor': BrowseQuery(type: 'movie', query: 'tom hanks'),
  };

  for (final e in queries.entries) {
    test('browse: ${e.key}', () async {
      final ms = await timeMs(() => repo.browse(e.value));
      final st = TitleRepository.browseStatement(
        e.value,
        bigGenre: e.value.genreId == 18 || e.value.genreId == 27,
      )!;
      await plan(e.key, st.sql, st.variables);
      final rows = await repo.browse(e.value);
      // ignore: avoid_print
      print(
        'TIME ${e.key}: $ms ms, ${rows.length} rows, first '
        '${rows.take(3).map((t) => t.title).toList()}',
      );
      expect(ms, lessThan(50));
    });
  }

  test('deep page and library filters', () async {
    const q = BrowseQuery(type: 'movie');
    final ms = await timeMs(() => repo.browse(q, offset: 3000));
    // ignore: avoid_print
    print('TIME popular movies offset 3000: $ms ms');
    expect(ms, lessThan(50));
  });

  test('deck, candidates and detail with 300 marks', () async {
    final top = await repo.browse(const BrowseQuery(type: 'movie'), limit: 300);
    for (var i = 0; i < top.length; i++) {
      final t = top[i];
      await repo.setRating(t.id, t.type, i % 7 == 0 ? 1 : 5);
    }
    final ms = await timeMs(() => repo.candidatesFor(type: 'movie'));
    final cands = await repo.candidatesFor(type: 'movie');
    // ignore: avoid_print
    print(
      'TIME candidatesFor: $ms ms, ${cands.length}, '
      '${cands.take(5).map((t) => t.title).toList()}',
    );
    await plan('candidates', candidatesSql, [
      const Variable('movie'),
      const Variable('[]'),
      const Variable('movie'),
      const Variable(30),
    ]);
    expect(ms, lessThan(50));

    final pop = await timeMs(
      () => repo.popularUnseen(type: 'movie', limit: 30),
    );
    final rel = await timeMs(() => repo.related(top.first.id, 'movie'));
    final one = await timeMs(() => repo.find(top.first.id, 'movie'));
    final picks = await timeMs(() => repo.onboardingPicks('movie'));
    final shows = await repo.onboardingPicks('tv');
    final movies = await repo.onboardingPicks('movie');
    // ignore: avoid_print
    print(
      'TIME popularUnseen $pop ms, related $rel ms, find $one ms, '
      'picks $picks ms (${movies.length} movies, ${shows.length} shows)',
    );
    expect(pop + rel + one + picks, lessThan(100));
  });

  test('a reply of ten titles resolves in one query', () async {
    const asked = [
      ('The Odyssey', 2026),
      ('Heat', 1995),
      ('Proxies', 2026),
      ('Conversations with a Killer', 2022),
      ('Dune: Part Two', 2024),
      ('The Matrix', 2016),
      ('Jurassic World', 2022),
      ('Love', null),
      ('Fast & Furious', 2009),
      ('Shōgun', 2024),
    ];
    final queries = [
      for (final (title, year) in asked)
        TitleMatchQuery(key: title, title: title, year: year),
    ];
    final ms = await timeMs(() => repo.matchTitles(queries));
    final found = await repo.matchTitles(queries, preferType: 'movie');
    // ignore: avoid_print
    print(
      'TIME matchTitles: $ms ms, found '
      '${found.map((k, v) => MapEntry(k, '${v.title} ${v.year}'))}',
    );
    expect(ms, lessThan(50));
  });

  test('suggestion candidates with 300 marks', () async {
    final top = await repo.browse(const BrowseQuery(type: 'movie'), limit: 300);
    for (final t in top) {
      await repo.setRating(t.id, t.type, 5);
    }
    final finder = CandidateFinder(repo);
    final cases = {
      'movies, no filter': (AskKind.movie, AskFilters.none),
      'any kind': (AskKind.any, AskFilters.none),
      'scary 90s': (AskKind.movie, parseAskFilters('scary 90s')),
      'drama + crime korean': (
        AskKind.movie,
        parseAskFilters('korean crime drama from 2010'),
      ),
      'rare: short western ja': (
        AskKind.movie,
        parseAskFilters('short Japanese western before 1970'),
      ),
      'tv comedy': (AskKind.tv, parseAskFilters('funny')),
      'like Heat': (AskKind.movie, parseAskFilters('movies like Heat')),
    };
    for (final e in cases.entries) {
      final (kind, filters) = e.value;
      List<Object> found = const [];
      final ms = await timeMs(() async {
        found = await finder.find(
          kind: kind,
          filters: filters,
          suggested: const {},
          seed: 1,
        );
        return found;
      });
      // ignore: avoid_print
      print('TIME candidates ${e.key}: $ms ms, ${found.length} titles');
      expect(ms, lessThan(100), reason: e.key);
    }
  });

  test('like X offers only related titles', () async {
    final finder = CandidateFinder(repo);
    Future<List<String>> offer(String text, String kind) async {
      final filters = parseAskFilters(text);
      var titles = <String>[];
      final ms = await timeMs(() async {
        final found = await finder.find(
          kind: kind,
          filters: filters,
          suggested: const {},
          seed: 1,
        );
        titles = [for (final t in found) '${t.title} (${t.year})'];
        return found;
      });
      // ignore: avoid_print
      print('TIME "$text": $ms ms, ${titles.length} titles: $titles');
      expect(ms, lessThan(100));
      return titles;
    }

    final dark = await offer('Any good series like Dark?', AskKind.tv);
    expect(dark.any((t) => t.startsWith('Bodies')), isTrue);
    expect(dark.any((t) => t.startsWith('Twin Peaks')), isTrue);
    for (final banned in [
      'Doraemon',
      'Sesame Street',
      'Saturday Night Live',
      'The Simpsons',
    ]) {
      expect(dark.any((t) => t.startsWith(banned)), isFalse, reason: banned);
    }
    expect(dark.length, lessThanOrEqualTo(30));
    await offer('movies like Inception', AskKind.movie);
  });
}
