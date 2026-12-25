// Timing and query-plan checks on the real catalog.
// Run: CATALOG_DB=/path/to/catalog.db flutter test test/shared/titles/real_catalog_test.dart
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movies_app/core/database/app_database.dart';
import 'package:movies_app/shared/titles/models/browse_query.dart';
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
}
