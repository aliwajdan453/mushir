// Run with CATALOG_DB=/path/to/catalog.db; checks timing and query plans.
import 'dart:io';

import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movies_app/core/database/app_database.dart';
import 'package:movies_app/modules/ask_ai/models/ask_ai_prompt.dart';
import 'package:movies_app/modules/ask_ai/models/ask_filters.dart';
import 'package:movies_app/modules/ask_ai/models/chat_dislikes.dart';
import 'package:movies_app/modules/ask_ai/repo/candidate_finder.dart';
import 'package:movies_app/shared/titles/models/browse_query.dart';
import 'package:movies_app/shared/titles/models/title_match.dart';
import 'package:movies_app/shared/titles/models/title_view.dart';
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
        found = (await finder.find(
          kind: kind,
          filters: filters,
          suggested: const {},
        )).titles;
        return found;
      });
      // ignore: avoid_print
      print('TIME candidates ${e.key}: $ms ms, ${found.length} titles');
      expect(ms, lessThan(100), reason: e.key);
    }
  });

  test('scary movies avoiding gore leave out gory titles, fast', () async {
    final horror = await repo.browse(
      const BrowseQuery(type: 'movie', genreId: 27),
      limit: 150,
    );
    for (final t in horror) {
      await repo.setRating(t.id, t.type, 5);
    }
    final finder = CandidateFinder(repo);
    final plain = parseAskFilters('Suggest 3 scary movies');
    final avoiding = plain.avoiding(keywords: dislikeThemes['gore']!);
    Future<List<TitleView>> run(AskFilters f) async => (await finder.find(
      kind: AskKind.movie,
      filters: f,
      suggested: const {},
      limit: 120,
    )).titles;
    final gory = dislikeThemes['gore']!.toSet();
    bool hasGore(TitleView t) => t.keywords.any(gory.contains);
    var found = <TitleView>[];
    final plainMs = await timeMs(() async => found = await run(plain));
    final withGore = found;
    final ms = await timeMs(() async => found = await run(avoiding));
    final names = [for (final t in found) '${t.title} (${t.year})'];
    // ignore: avoid_print
    print(
      'TIME scary: $plainMs ms plain, $ms ms avoiding gore, '
      '${found.length} titles (${withGore.where(hasGore).length} gory ones '
      'without the rule)',
    );
    expect(withGore.any(hasGore), isTrue);
    expect(found.any(hasGore), isFalse);
    expect(names, isNot(contains('The House That Jack Built (2018)')));
    expect(names, isNot(contains('The Collector (2009)')));
    expect(found.length, greaterThanOrEqualTo(12));
    expect(ms, lessThan(150));
  });

  test('taste search and profile time, with reasons', () async {
    final top = await repo.browse(const BrowseQuery(type: 'movie'), limit: 300);
    for (var i = 0; i < top.length; i++) {
      await repo.setRating(top[i].id, top[i].type, i % 5 == 0 ? 5 : 4);
    }
    final finder = CandidateFinder(repo);
    final cold = Stopwatch()..start();
    await finder.find(
      kind: AskKind.movie,
      filters: AskFilters.none,
      suggested: const {},
    );
    // ignore: avoid_print
    print('TIME first taste search: ${cold.elapsedMilliseconds} ms');
    late CandidateResult found;
    final ms = await timeMs(() async {
      found = await finder.find(
        kind: AskKind.movie,
        filters: parseAskFilters('a funny movie'),
        suggested: const {},
      );
      return found;
    });
    // ignore: avoid_print
    print(
      'TIME taste search: $ms ms, ${found.titles.length} titles, '
      '${found.because.length} reasons, first ${found.titles.take(3).map((t) => '${t.title} <- ${found.because[(id: t.id, type: t.type)]}').toList()}',
    );
    expect(ms, lessThan(60));
    expect(found.titles, hasLength(30));
    expect(found.because, isNotEmpty);
    final profile = await timeMs(repo.tasteProfile);
    final taste = await repo.tasteProfile();
    // ignore: avoid_print
    print(
      'TIME tasteProfile: $profile ms, ${taste.movie.titles} titles, genres '
      '${taste.movie.genreIds}, decades ${taste.movie.decades}, '
      'people ${taste.movie.people}, avoid ${taste.movie.avoidGenreIds} '
      '${taste.movie.avoidDecades} ${taste.movie.avoidLanguages}',
    );
    expect(profile, lessThan(60));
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
        );
        titles = [for (final t in found.titles) '${t.title} (${t.year})'];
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

  group('request rules against the real catalog', () {
    Future<CandidateResult> ask(String text) {
      final kind = askKindOf(text);
      return CandidateFinder(repo).find(
        kind: kind,
        filters: parseAskFilters(text, now: DateTime(2026, 6)),
        suggested: const {},
      );
    }

    test('1. one good movie asks for one', () {
      expect(askSuggestionCount('Recommend one good movie', AskKind.movie), 1);
    });

    test('2. under 90 minutes keeps movies at or under 90', () async {
      final found = await ask('a comedy movie under 90 minutes');
      expect(found.titles, isNotEmpty);
      expect(found.relaxed, isNot(contains('length')));
      expect(found.titles.every((t) => (t.runtime ?? 999) <= 90), isTrue);
    });

    test('3. Best Christopher Nolan movies are his', () async {
      final found = await ask('Best Christopher Nolan movies');
      expect(found.unknownPerson, isNull);
      expect(found.titles, isNotEmpty);
      for (final t in found.titles) {
        expect(
          [...t.directors, ...t.cast].contains('Christopher Nolan'),
          isTrue,
          reason: t.title,
        );
      }
    });

    test('4. with Tom Hanks keeps his titles', () async {
      final found = await ask('movies with Tom Hanks');
      expect(found.titles, isNotEmpty);
      expect(found.titles.every((t) => t.cast.contains('Tom Hanks')), isTrue);
    });

    test('5. an unknown name is dropped and reported', () async {
      final found = await ask('Best Zzyzx Qwertyu movies');
      expect(found.unknownPerson, 'Zzyzx Qwertyu');
      expect(found.titles, isNotEmpty);
    });

    test('6. like the godfather anchors on The Godfather', () async {
      final found = await ask('movies like the godfather');
      expect(found.anchor?.title, 'The Godfather');
      expect(found.likeNotFound, isFalse);
    });

    test('7. titles with in, from, and keep their name', () async {
      expect(
        (await ask('movies like Lost in Translation')).anchor?.title,
        'Lost in Translation',
      );
      expect(
        (await ask('movies like Escape from New York')).anchor?.title,
        'Escape from New York',
      );
      expect(
        (await ask('movies like Dances with Wolves')).anchor?.title,
        'Dances with Wolves',
      );
    });

    test('remakes anchor on the most voted title', () async {
      final cases = {
        'Movies like Dune': 'Dune',
        'Shows like The Office': 'The Office',
        'Something like Dark': 'Dark',
        'movies like how to train your dragon': 'How to Train Your Dragon',
        'Movies like Beauty and the Beast': 'Beauty and the Beast',
      };
      for (final e in cases.entries) {
        final found = await ask(e.key);
        expect(found.anchor?.title, e.value, reason: e.key);
        expect(found.likeNotFound, isFalse, reason: e.key);
      }
      expect((await ask('Movies like It')).anchor?.title.toLowerCase(), 'it');
    });

    test('Nolan from the 2000s keeps exact titles first', () async {
      final found = await ask('a movie by Christopher Nolan from the 2000s');
      expect(found.exactCount, greaterThan(0));
      for (final t in found.titles.take(found.exactCount)) {
        expect(t.year! >= 2000 && t.year! <= 2009, isTrue, reason: t.title);
        expect(t.directors, contains('Christopher Nolan'));
      }
    });

    test('8. Breaking Bad but funnier still anchors Breaking Bad', () async {
      final found = await ask('Shows like Breaking Bad but funnier');
      expect(found.anchor?.title, 'Breaking Bad');
    });

    test('9. scary TV shows are shows with horror keywords', () async {
      final found = await ask('scary TV shows');
      expect(found.titles, isNotEmpty);
      expect(found.titles.every((t) => t.type == 'tv'), isTrue);
      const words = [
        'horror',
        'supernatural',
        'ghost',
        'haunted',
        'vampire',
        'zombie',
        'demon',
        'slasher',
      ];
      final hits = found.titles.where(
        (t) => t.keywords.any((k) => words.any(k.toLowerCase().contains)),
      );
      expect(hits.length, found.titles.length);
    });

    test('10. romantic comedies of the 90s and Korean thrillers', () async {
      expect(askCountOf('Suggest 5 romantic comedies from the 90s'), 5);
      final romcom = await ask('Suggest 5 romantic comedies from the 90s');
      expect(romcom.titles, isNotEmpty);
      expect(romcom.titles.every((t) => t.type == 'movie'), isTrue);
      expect(
        romcom.titles.every((t) => t.year! >= 1990 && t.year! <= 1999),
        isTrue,
      );
      final thrillers = await ask('Korean thrillers from the 2010s');
      expect(thrillers.titles.every((t) => t.type == 'movie'), isTrue);
      expect(thrillers.titles.every((t) => t.originalLanguage == 'ko'), isTrue);
    });
  });
}
