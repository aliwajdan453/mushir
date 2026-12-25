import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:movies_app/core/database/app_database.dart';
import 'package:movies_app/core/database/app_database_provider.dart';
import 'package:movies_app/core/design_system/foundations/app_theme.dart';
import 'package:movies_app/modules/my_list/views/my_list_page.dart';
import 'package:movies_app/shared/titles/models/browse_query.dart';
import 'package:movies_app/shared/titles/models/title_view.dart';
import 'package:movies_app/shared/titles/view_models/marks.dart';

import '../../support/fakes.dart';
import '../../support/test_catalog.dart';

const _variant = TargetPlatformVariant({
  TargetPlatform.iOS,
  TargetPlatform.android,
});

void main() {
  setUpAll(loadFonts);

  final tab = find.descendant(
    of: find.byKey(const ValueKey('home-nav')),
    matching: find.text('My List'),
  );
  final scrollable = find.descendant(
    of: find.byType(CustomScrollView),
    matching: find.byType(Scrollable),
  );

  List<TitleView> many() => [for (var i = 1; i <= 30; i++) fakeTitle(i)];

  Future<void> openMyList(WidgetTester tester) async {
    await tester.tap(find.text('My List'));
    await tester.pumpAndSettle();
  }

  testWidgets('tab opens on the watchlist, newest marks first', (tester) async {
    useSurface(tester);
    final queries = <BrowseQuery>[];
    await tester.pumpWidget(
      testApp(
        browse: (q) {
          queries.add(q);
          return page([]);
        },
      ),
    );
    await tester.pumpAndSettle();
    await openMyList(tester);
    expect(find.text('Nothing to watch yet'), findsOneWidget);
    expect(
      queries.last,
      const BrowseQuery(
        type: 'movie',
        filter: LibraryFilter.watchlist,
        sort: BrowseSort.recentlyMarked,
      ),
    );
  }, variant: _variant);

  testWidgets('each segment and pill sends the right query', (tester) async {
    useSurface(tester);
    final queries = <BrowseQuery>[];
    await tester.pumpWidget(
      testApp(
        browse: (q) {
          queries.add(q);
          return page([]);
        },
      ),
    );
    await tester.pumpAndSettle();
    await openMyList(tester);

    await tester.tap(find.byKey(const ValueKey('my-list-Favorites')));
    await tester.pumpAndSettle();
    expect(queries.last.filter, LibraryFilter.favorites);
    expect(queries.last.type, 'movie');

    await tester.tap(find.byKey(const ValueKey('my-list-tv')));
    await tester.pumpAndSettle();
    expect(queries.last.filter, LibraryFilter.favorites);
    expect(queries.last.type, 'tv');
    expect(queries.last.sort, BrowseSort.recentlyMarked);

    await tester.tap(find.byKey(const ValueKey('my-list-Watchlist')));
    await tester.pumpAndSettle();
    expect(queries.last.filter, LibraryFilter.watchlist);
    expect(queries.last.type, 'tv');

    await tester.tap(find.byKey(const ValueKey('my-list-movie')));
    await tester.pumpAndSettle();
    expect(queries.last.type, 'movie');
  }, variant: _variant);

  testWidgets('both empty states show their copy', (tester) async {
    useSurface(tester);
    await tester.pumpWidget(testApp(browse: (_) => page([])));
    await tester.pumpAndSettle();
    await openMyList(tester);
    expect(find.text('Nothing to watch yet'), findsOneWidget);
    expect(
      find.text('Open a title and add it to your watchlist.'),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('my-list-Favorites')));
    await tester.pumpAndSettle();
    expect(find.text('No favorites yet'), findsOneWidget);
    expect(
      find.text('Open a title and mark it as a favorite.'),
      findsOneWidget,
    );
  }, variant: _variant);

  testWidgets('switching segment never shows the old titles', (tester) async {
    useSurface(tester);
    await tester.pumpWidget(
      testApp(
        browse: (q) async {
          if (q.filter == LibraryFilter.favorites) {
            await Future<void>.delayed(const Duration(seconds: 1));
            return page([fakeTitle(2)]);
          }
          return page([fakeTitle(1)]);
        },
      ),
    );
    await tester.pumpAndSettle();
    await openMyList(tester);
    expect(find.byKey(const ValueKey('tile-movie-1')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('my-list-Favorites')));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const ValueKey('tile-movie-1')), findsNothing);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('tile-movie-2')), findsOneWidget);
  }, variant: _variant);

  testWidgets('tap opens the title', (tester) async {
    useSurface(tester);
    await tester.pumpWidget(
      testApp(browse: (_) => page([fakeTitle(5, watchlisted: true)])),
    );
    await tester.pumpAndSettle();
    await openMyList(tester);
    await tester.tap(find.byKey(const ValueKey('tile-movie-5')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('detail-watched')), findsOneWidget);
  }, variant: _variant);

  testWidgets('removing the last watchlist title shows the empty state', (
    tester,
  ) async {
    useSurface(tester);
    late Directory dir;
    late AppDatabase db;
    await tester.runAsync(() async {
      dir = Directory.systemTemp.createTempSync('my_list');
      db = openDb(dir);
    });
    addTearDown(() async {
      await tester.runAsync(db.close);
      dir.deleteSync(recursive: true);
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWith((ref) async => db)],
        child: MaterialApp(
          theme: buildAppTheme(),
          home: const Scaffold(body: MyListPage()),
        ),
      ),
    );
    final container = ProviderScope.containerOf(
      tester.element(find.byType(MyListPage)),
    );
    final marks = container.read(marksProvider.notifier);
    await tester.runAsync(() => marks.setWatchlisted(3, 'movie', true));
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await tester.pump();
    expect(find.byKey(const ValueKey('tile-movie-3')), findsOneWidget);

    await tester.runAsync(() => marks.setWatchlisted(3, 'movie', false));
    await tester.pump();
    expect(find.byKey(const ValueKey('tile-movie-3')), findsNothing);
    expect(find.text('Nothing to watch yet'), findsOneWidget);
  }, variant: _variant);

  testWidgets('my list fits text scale 2.0 on a small phone', (tester) async {
    useSurface(tester, textScale: 2);
    await tester.pumpWidget(testApp(browse: (_) => page([])));
    await tester.pumpAndSettle();
    await openMyList(tester);
    expect(tester.takeException(), isNull);
  }, variant: _variant);

  testWidgets('controls stay pinned after scrolling', (tester) async {
    useSurface(tester);
    await tester.pumpWidget(testApp(browse: (_) => page(many())));
    await tester.pumpAndSettle();
    await openMyList(tester);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -500));
    await tester.pumpAndSettle();
    for (final key in const [
      'my-list-Watchlist',
      'my-list-Favorites',
      'my-list-movie',
      'my-list-tv',
    ]) {
      expect(find.byKey(ValueKey(key)).hitTestable(), findsOneWidget);
    }
  }, variant: _variant);

  testWidgets('a new segment returns to the top', (tester) async {
    useSurface(tester);
    await tester.pumpWidget(testApp(browse: (_) => page(many())));
    await tester.pumpAndSettle();
    await openMyList(tester);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -500));
    await tester.pumpAndSettle();
    final position = tester.state<ScrollableState>(scrollable.first).position;
    expect(position.pixels, greaterThan(0));
    await tester.tap(find.byKey(const ValueKey('my-list-Favorites')));
    await tester.pumpAndSettle();
    expect(position.pixels, 0);
  }, variant: _variant);

  testWidgets('tapping the active My List tab scrolls to the top', (
    tester,
  ) async {
    useSurface(tester);
    await tester.pumpWidget(testApp(browse: (_) => page(many())));
    await tester.pumpAndSettle();
    await openMyList(tester);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -500));
    await tester.pumpAndSettle();
    final position = tester.state<ScrollableState>(scrollable.first).position;
    expect(position.pixels, greaterThan(0));

    await tester.tap(tab);
    await tester.pumpAndSettle();
    expect(position.pixels, 0);
  }, variant: _variant);
}
