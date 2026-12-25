import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movies_app/core/database/app_database.dart';
import 'package:movies_app/core/database/app_database_provider.dart';
import 'package:movies_app/modules/detail/providers/title_detail_providers.dart';
import 'package:movies_app/modules/discover/view_models/deck.dart';
import 'package:movies_app/modules/onboarding/providers/onboarding_picks_provider.dart';
import 'package:movies_app/shared/onboarding/view_models/onboarding.dart';
import 'package:movies_app/shared/titles/models/browse_query.dart';
import 'package:movies_app/shared/titles/providers/title_repository_provider.dart';
import 'package:movies_app/shared/titles/repo/search_query.dart';
import 'package:movies_app/shared/titles/view_models/browse.dart';
import 'package:movies_app/shared/titles/view_models/marks.dart';

import '../../support/test_catalog.dart';

void main() {
  late Directory dir;
  late AppDatabase db;
  late ProviderContainer c;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('providers');
    db = openDb(dir);
    c = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWith((ref) async => db)],
    );
  });
  tearDown(() async {
    c.dispose();
    await db.close();
    dir.deleteSync(recursive: true);
  });

  Marks marks() => c.read(marksProvider.notifier);
  const movies = BrowseQuery(type: 'movie');

  // Screens keep their providers alive by watching them; do the same here.
  Future<BrowsePage> page(BrowseQuery q) {
    c.listen(browseProvider(q), (_, _) {});
    return c.read(browseProvider(q).future);
  }

  List<int> ids(BrowsePage p) => [for (final t in p.titles) t.id];

  group('browse', () {
    test('pages without duplicates, newest popularity first', () async {
      final first = await page(movies);
      expect(first.titles.length, 60);
      expect(first.hasMore, isTrue);
      expect(ids(first).take(3), [1, 2, 3]);

      final notifier = c.read(browseProvider(movies).notifier);
      await Future.wait([notifier.loadMore(), notifier.loadMore()]);
      final second = await page(movies);
      expect(second.titles.length, 120);
      expect(second.hasMore, isFalse);
      expect(ids(second).toSet().length, 120);
      await notifier.loadMore(); // nothing left, no change
      expect(c.read(browseProvider(movies)).value!.titles.length, 120);
    });

    test('same id is a movie and a show', () async {
      final shows = await page(const BrowseQuery(type: 'tv'));
      expect(shows.titles.first.type, 'tv');
      await marks().setWatched(1, 'movie', true);
      final show = await c.read(titleByIdProvider(1, 'tv').future);
      final movie = await c.read(titleByIdProvider(1, 'movie').future);
      expect(show!.watched, isFalse);
      expect(movie!.watched, isTrue);
      expect(show.title, 'Show 1');
      expect(movie.title, 'Movie 1');
    });

    test('genre, sorts and library filters', () async {
      final g = await page(const BrowseQuery(type: 'movie', genreId: 28));
      expect(g.titles.every((t) => t.genreIds.contains(28)), isTrue);
      expect(g.titles.length, 60);

      final top = await page(
        const BrowseQuery(type: 'movie', sort: BrowseSort.topRated),
      );
      expect(top.titles.length, 60);

      final newest = await page(
        const BrowseQuery(type: 'movie', sort: BrowseSort.newest),
      );
      final dates = [for (final t in newest.titles) t.releaseDate!];
      expect(dates, [...dates]..sort((a, b) => b.compareTo(a)));
      expect(ids(newest), isNot(contains(99))); // vote_count 3 < 5

      await marks().setWatched(5, 'movie', true);
      await marks().setRating(6, 'movie', 4);
      await marks().setNotInterested(8, 'movie', true);
      Future<List<int>> lib(LibraryFilter f) async =>
          ids(await page(BrowseQuery(type: 'movie', filter: f)))..sort();
      expect(await lib(LibraryFilter.watched), [5, 6]);
      expect(await lib(LibraryFilter.rated), [6]);
      expect(await lib(LibraryFilter.notInterested), [8]);
      final both = await page(
        const BrowseQuery(
          type: 'movie',
          filter: LibraryFilter.watched,
          genreId: 28,
        ),
      );
      expect(ids(both), [6]);
    });

    test(
      'marks patch open lists in place and drop titles leaving a filter',
      () async {
        await marks().setWatched(5, 'movie', true);
        const watched = BrowseQuery(
          type: 'movie',
          filter: LibraryFilter.watched,
        );
        expect(ids(await page(watched)), [5]);
        expect(ids(await page(movies)).take(5), [1, 2, 3, 4, 5]);

        await marks().setRating(5, 'movie', 5);
        expect(c.read(browseProvider(movies)).value!.titles[4].rating, 5);
        expect(ids(c.read(browseProvider(watched)).value!), [5]);

        await marks().setWatched(5, 'movie', false);
        expect(
          c.read(browseProvider(movies)).value!.titles[4].watched,
          isFalse,
        );
        expect(c.read(browseProvider(watched)).value!.titles, isEmpty);

        // Entering a filter reloads it.
        await marks().setWatched(9, 'movie', true);
        await Future<void>.delayed(const Duration(milliseconds: 50));
        expect(ids(await page(watched)), [9]);
      },
    );

    test('fts: diacritics, prefixes and odd input', () async {
      Future<List<int>> find(String q) async =>
          ids(await page(BrowseQuery(type: 'tv', query: q)));
      expect(await find('shogun'), [5]);
      expect(await find('Shōg'), [5]);
      expect(await find('  SHOGUN  '), [5]);
      for (final odd in [
        '"',
        "'",
        '*',
        '-',
        'AND',
        'NEAR(',
        'title:',
        '"unclosed',
        'a OR b',
        '(((',
        '\u{1F3AC}',
        '%_\\',
        '',
        '   ',
      ]) {
        await find(odd); // must not throw
      }
      expect(await find('\u{1F3AC}'), isEmpty);
      expect((await find('s')).length, 60); // single letter: title prefix
      expect((await find('S')).first, 1);
      expect((await find('')).length, 60);
      expect(await find('Show 12'), [12]); // exact title ranks first
      // Searches actor and director names too.
      expect(await find('Director 7'), contains(7));
    });

    test('ftsMatch only emits quoted tokens', () {
      expect(ftsMatch('a "b" -c*'), '"a"* "b"* "c"*');
      expect(ftsMatch('\u{1F3AC}'), isNull);
      expect(ftsMatch(''), isNull);
    });
  });

  group('detail', () {
    test('titleById has full fields', () async {
      final t = (await c.read(titleByIdProvider(7, 'movie').future))!;
      expect(t.title, 'Shōgun Movie');
      expect(t.cast, ['Actor 7', 'Someone']);
      expect(t.directors, ['Director 7']);
      expect(t.voteCount, greaterThan(0));
      expect(await c.read(titleByIdProvider(7000, 'movie').future), isNull);
    });

    test('related: recommendations first, deduped, in-catalog first', () async {
      await marks().setWatched(13, 'movie', true);
      final r = await c.read(relatedTitlesProvider(1, 'movie').future);
      expect([for (final x in r) x.id], [10, 11, 12, 13, 9000]);
      expect(r.last.inCatalog, isFalse);
      expect(r.last.title, 'Outsider');
      expect(r.firstWhere((x) => x.id == 13).watched, isTrue);
    });

    test('detail follows its own mark only', () async {
      final sub = c.listen(titleByIdProvider(3, 'movie'), (_, _) {});
      await c.read(titleByIdProvider(3, 'movie').future);
      await marks().setRating(3, 'movie', 2);
      final t = await c.read(titleByIdProvider(3, 'movie').future);
      expect(t!.rating, 2);
      expect(t.watched, isTrue);
      sub.close();
    });
  });

  group('marks', () {
    test('semantics and undo', () async {
      final m = marks();
      await m.setRating(1, 'movie', 4);
      var cur = await m.current(1, 'movie');
      expect((cur.watched, cur.rating), (true, 4));

      final before = cur;
      await m.setNotInterested(1, 'movie', true);
      cur = await m.current(1, 'movie');
      expect((cur.watched, cur.rating, cur.notInterested), (false, null, true));

      await m.restore(before);
      cur = await m.current(1, 'movie');
      expect(cur, before);

      await m.setRating(1, 'movie', 9); // out of range ignored
      expect((await m.current(1, 'movie')).rating, 4);
      await m.setRating(1, 'movie', null);
      cur = await m.current(1, 'movie');
      expect((cur.watched, cur.rating), (true, null));
    });

    test('upsert touches only present columns; watchedAt set once', () async {
      final m = marks();
      await m.setRating(2, 'movie', 5);
      final first = await (db.select(
        db.userMarks,
      )..where((x) => x.titleId.equals(2))).getSingle();
      await Future<void>.delayed(const Duration(milliseconds: 1100));
      await m.setRating(2, 'movie', 3);
      await m.setNotInterested(2, 'movie', false); // must not clear watched
      final row = await (db.select(
        db.userMarks,
      )..where((x) => x.titleId.equals(2))).getSingle();
      expect(row.watched, isTrue);
      expect(row.watchedAt, first.watchedAt);
      expect(row.updatedAt!.isAfter(first.updatedAt!), isTrue);
    });
  });

  group('lists', () {
    Future<UserMark> row(int id, [String type = 'movie']) =>
        (db.select(db.userMarks)
              ..where((x) => x.titleId.equals(id))
              ..where((x) => x.type.equals(type)))
            .getSingle();

    test('watched clears the watchlist; rating does too', () async {
      await marks().setWatchlisted(1, 'movie', true);
      expect((await row(1)).watchlisted, isTrue);
      await marks().setWatched(1, 'movie', true);
      expect((await row(1)).watchlisted, isFalse);

      await marks().setWatchlisted(2, 'movie', true);
      await marks().setRating(2, 'movie', 4);
      expect((await row(2)).watchlisted, isFalse);

      await marks().setWatchlisted(3, 'movie', true);
      await marks().rateAndReview(3, 'movie', rating: 2, review: 'meh');
      final r = await row(3);
      expect((r.watchlisted, r.watched, r.rating), (false, true, 2));
    });

    test('onboarding picks clear the watchlist', () async {
      await marks().setWatchlisted(4, 'movie', true);
      final repo = await c.read(titleRepositoryProvider.future);
      await repo.markAllWatched([(id: 4, type: 'movie')], flag: 'f');
      expect((await row(4)).watchlisted, isFalse);
    });

    test('passing clears favorite and watchlist, keeps the review', () async {
      await marks().setFavorite(1, 'movie', true);
      await marks().rateAndReview(1, 'movie', rating: 5, review: 'loved');
      await marks().setNotInterested(1, 'movie', true);
      final r = await row(1);
      expect(
        (r.favorite, r.watchlisted, r.notInterested),
        (false, false, true),
      );
      expect((r.watched, r.rating, r.review), (false, null, 'loved'));

      await marks().setNotInterested(2, 'movie', true);
      await marks().setWatchlisted(2, 'movie', true);
      expect((await row(2)).notInterested, isFalse);
    });

    test(
      'favorite clears not interested; watched titles are not listed',
      () async {
        await marks().setNotInterested(1, 'movie', true);
        await marks().setFavorite(1, 'movie', true);
        final r = await row(1);
        expect((r.favorite, r.notInterested), (true, false));

        await marks().setWatched(2, 'movie', true);
        await marks().setWatchlisted(2, 'movie', true);
        expect((await row(2)).watchlisted, isFalse);

        await marks().setWatchlisted(3, 'movie', true);
        await marks().setWatchlisted(3, 'movie', false);
        expect((await row(3)).watchlisted, isFalse);
      },
    );

    test(
      'rateAndReview: null rating keeps watched; blank review is null',
      () async {
        await marks().rateAndReview(
          1,
          'movie',
          rating: null,
          review: '  why  ',
        );
        var r = await row(1);
        expect((r.watched, r.rating, r.review), (false, null, 'why'));

        await marks().setWatched(2, 'movie', true);
        await marks().rateAndReview(2, 'movie', rating: 3, review: '   ');
        r = await row(2);
        expect((r.watched, r.rating, r.review), (true, 3, null));
        await marks().rateAndReview(2, 'movie', rating: null, review: 'x');
        r = await row(2);
        expect((r.watched, r.rating, r.review), (true, null, 'x'));

        await marks().rateAndReview(2, 'movie', rating: 9, review: 'ignored');
        expect((await row(2)).review, 'x');
      },
    );

    test('review with quotes and emoji round-trips', () async {
      const text = 'It\'s "bad" \u{1F3AC}\u{1F44E}; DROP TABLE x;--';
      await marks().rateAndReview(1, 'movie', rating: 1, review: text);
      expect((await row(1)).review, text);
      final t = (await c.read(titleByIdProvider(1, 'movie').future))!;
      expect(t.review, text);
      expect(t.favorite, isFalse);
    });

    test('undo restores favorite, watchlist and review', () async {
      await marks().setFavorite(1, 'movie', true);
      await marks().setWatchlisted(1, 'movie', true);
      await marks().rateAndReview(1, 'movie', rating: null, review: 'later');
      final before = await marks().current(1, 'movie');
      expect(
        (before.favorite, before.watchlisted, before.review),
        (true, true, 'later'),
      );
      await marks().setNotInterested(1, 'movie', true);
      await marks().restore(before);
      expect(await marks().current(1, 'movie'), before);
    });

    test('lists filter, order and patch live', () async {
      const watchlist = BrowseQuery(
        type: 'movie',
        filter: LibraryFilter.watchlist,
        sort: BrowseSort.recentlyMarked,
      );
      const favorites = BrowseQuery(
        type: 'movie',
        filter: LibraryFilter.favorites,
        sort: BrowseSort.recentlyMarked,
      );
      await marks().setWatchlisted(5, 'movie', true);
      await Future<void>.delayed(const Duration(milliseconds: 1100));
      await marks().setWatchlisted(6, 'movie', true);
      await marks().setFavorite(7, 'movie', true);
      expect(ids(await page(watchlist)), [6, 5]);
      expect(ids(await page(favorites)), [7]);

      await marks().setWatched(5, 'movie', true);
      expect(ids(c.read(browseProvider(watchlist)).value!), [6]);
      await marks().setFavorite(8, 'movie', true);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(ids(await page(favorites)).toSet(), {7, 8});
      expect(
        c.read(browseProvider(favorites)).value!.titles.first.favorite,
        isTrue,
      );

      // recentlyMarked with filter all falls back to popular.
      final all = await page(
        const BrowseQuery(type: 'movie', sort: BrowseSort.recentlyMarked),
      );
      expect(ids(all).take(3), [1, 2, 3]);
    });

    test('deck drops a watchlisted card and restores it', () async {
      c.listen(deckProvider('movie'), (_, _) {});
      await c.read(deckProvider('movie').future);
      List<int> d() => [
        for (final t in c.read(deckProvider('movie')).value!) t.id,
      ];
      expect(d(), contains(1));
      final before = await marks().current(1, 'movie');
      await marks().setWatchlisted(1, 'movie', true);
      expect(d(), isNot(contains(1)));
      await marks().restore(before);
      expect(d().first, 1);
    });

    test('recentReleases honours now, year and poster', () async {
      final repo = await c.read(titleRepositoryProvider.future);
      final now = DateTime(2012, 6);
      final titles = await repo.recentReleases('movie', now: now);
      expect(titles, isNotEmpty);
      expect(titles.every((t) => t.year! >= 2011), isTrue);
      expect(
        titles.every((t) => t.releaseDate!.compareTo('2012-06-01') <= 0),
        isTrue,
      );
      expect(titles.every((t) => t.posterPath != null), isTrue);
      expect(titles.map((t) => t.id), isNot(contains(12)));
      expect(titles.map((t) => t.id), isNot(contains(13))); // year 2013
      final limited = await repo.recentReleases('movie', limit: 2, now: now);
      expect(limited.length, 2);
      expect(await c.read(recentReleasesProvider('movie').future), isNotNull);
    });
  });

  group('deck', () {
    Future<List<int>> deck([String type = 'movie']) async {
      c.listen(deckProvider(type), (_, _) {}); // screens keep it alive
      if (!c.read(deckProvider(type)).hasValue) {
        await c.read(deckProvider(type).future);
      }
      return [for (final t in c.read(deckProvider(type)).value!) t.id];
    }

    test(
      'without marks it is popular titles, 30 cards, posters only',
      () async {
        final d = await deck();
        expect(d.length, 30);
        expect(d.take(3), [1, 2, 3]);
        expect(d, isNot(contains(12))); // no poster
      },
    );

    test('liked titles lead; disliked related and seen are excluded', () async {
      await marks().setWatched(1, 'movie', true);
      await marks().setRating(2, 'movie', 5);
      await marks().setRating(4, 'movie', 1); // dislikes everything 4 points to
      c.invalidate(deckProvider('movie'));
      final d = await deck();
      // 11 ranks above 20; 10 is cut by disliked 4; 12 has no poster; 13 weak.
      expect(d.take(3), [11, 20, 13]);
      expect(d, isNot(containsAll([1, 2, 4])));
      // Popular filler may still contain 10; only the related list drops it.
      final repo = await c.read(titleRepositoryProvider.future);
      final related = [
        for (final t in await repo.candidatesFor(type: 'movie')) t.id,
      ];
      expect(related, [11, 20, 13]);
      expect(d.toSet().length, d.length);
    });

    test('marks remove cards, refill appends and never reorders', () async {
      var d = await deck();
      final before = List.of(d);
      for (final id in before.take(16)) {
        await marks().setWatched(id, 'movie', true);
      }
      await Future<void>.delayed(const Duration(milliseconds: 200));
      d = await deck();
      expect(d.length, greaterThanOrEqualTo(15));
      // Remaining original cards keep their relative order, new ones follow.
      final kept = before.skip(16).toList();
      expect(d.take(kept.length), kept);
      expect(d.toSet().length, d.length);
    });

    test('undo brings the card back on top; remove never repeats', () async {
      final d = await deck();
      final first = d.first;
      final prev = await marks().current(first, 'movie');
      await marks().setNotInterested(first, 'movie', true);
      expect(await deck(), isNot(contains(first)));
      await marks().restore(prev);
      expect((await deck()).first, first);

      c.read(deckProvider('movie').notifier).remove(first);
      expect(await deck(), isNot(contains(first)));
    });
  });

  group('onboarding', () {
    test('picks, complete, skip, reset', () async {
      final picks = await c.read(onboardingPicksProvider('movie').future);
      expect(picks, isNotEmpty);
      expect(picks.every((t) => (t.voteAverage ?? 0) >= 8), isTrue);
      expect(picks.every((t) => t.voteCount >= 200), isTrue);
      final counts = [for (final t in picks) t.voteCount];
      expect(counts, [...counts]..sort((a, b) => b.compareTo(a)));

      expect(await c.read(onboardingProvider.future), isFalse);
      final chosen = {for (final t in picks.take(3)) (id: t.id, type: t.type)};
      await c.read(onboardingProvider.notifier).complete(chosen);
      expect(c.read(onboardingProvider).value, isTrue);
      for (final p in chosen) {
        final m = await marks().current(p.id, p.type);
        expect((m.watched, m.rating), (true, null));
      }
      // The flag survives a fresh read of the database.
      final repo = await c.read(titleRepositoryProvider.future);
      expect(await repo.readState(onboardingFlag), isNotNull);

      await c.read(onboardingProvider.notifier).reset();
      expect(c.read(onboardingProvider).value, isFalse);
      await c.read(onboardingProvider.notifier).skip();
      expect(c.read(onboardingProvider).value, isTrue);
    });
  });
}
