import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:movies_app/shared/titles/models/browse_query.dart';
import 'package:movies_app/shared/titles/models/title_view.dart';

import '../../support/fakes.dart';

const _variant = TargetPlatformVariant({
  TargetPlatform.iOS,
  TargetPlatform.android,
});

void main() {
  setUpAll(loadFonts);

  final tab = find.descendant(
    of: find.byKey(const ValueKey('home-nav')),
    matching: find.text('Library'),
  );
  final scrollable = find.descendant(
    of: find.byType(CustomScrollView),
    matching: find.byType(Scrollable),
  );

  List<TitleView> many() => [for (var i = 1; i <= 30; i++) fakeTitle(i)];

  Future<void> openLibrary(WidgetTester tester) async {
    await tester.tap(find.text('Library'));
    await tester.pumpAndSettle();
  }

  testWidgets('empty states follow the filter and the search', (tester) async {
    useSurface(tester);
    await tester.pumpWidget(testApp(browse: (_) => page([])));
    await tester.pumpAndSettle();
    await openLibrary(tester);

    await tester.tap(find.byKey(const ValueKey('filter-watched')));
    await tester.pumpAndSettle();
    expect(find.text('Nothing watched yet'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('filter-rated')));
    await tester.pumpAndSettle();
    expect(find.text('No ratings yet'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('filter-notInterested')));
    await tester.pumpAndSettle();
    expect(find.text('Nothing passed on'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('filter-all')));
    await tester.enterText(
      find.descendant(
        of: find.byKey(const ValueKey('library-search')),
        matching: find.byType(TextField),
      ),
      'qqq',
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(find.text('No results'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('grid shows posters and marks, tap opens detail', (tester) async {
    useSurface(tester);
    await tester.pumpWidget(
      testApp(
        browse: (_) => page([
          fakeTitle(1),
          fakeTitle(2, watched: true),
          fakeTitle(3, rating: 4),
        ]),
      ),
    );
    await tester.pumpAndSettle();
    await openLibrary(tester);
    expect(find.byKey(const ValueKey('tile-movie-2')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('Title 2.*watched')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('Title 3.*rated 4')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('tile-movie-1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('detail-watched')), findsOneWidget);
  });

  testWidgets('redo onboarding returns to the intro', (tester) async {
    useSurface(tester);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    await openLibrary(tester);
    await tester.tap(find.byKey(const ValueKey('library-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Redo onboarding'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('redo-confirm')));
    await tester.pumpAndSettle();
    expect(find.text('Welcome to Mushir'), findsOneWidget);
    expect(BrowseSort.values, isNotEmpty);
  });

  testWidgets('library fits text scale 2.0 on a small phone', (tester) async {
    useSurface(tester, textScale: 2);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    await openLibrary(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('filter sheet sets genre and sort, Reset clears', (tester) async {
    useSurface(tester);
    final queries = <BrowseQuery>[];
    await tester.pumpWidget(
      testApp(
        browse: (query) {
          queries.add(query);
          return page([fakeTitle(1)]);
        },
      ),
    );
    await tester.pumpAndSettle();
    await openLibrary(tester);
    expect(find.bySemanticsLabel('Filter'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('library-filter')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('sort-BrowseSort.topRated')));
    await tester.pumpAndSettle();
    final genre = find.byKey(const ValueKey('genre-18'));
    await tester.ensureVisible(genre);
    await tester.pumpAndSettle();
    await tester.tap(genre);
    await tester.pumpAndSettle();
    expect(queries.last.sort, BrowseSort.topRated);
    expect(queries.last.genreId, 18);

    await tester.tap(find.byKey(const ValueKey('filter-reset')));
    await tester.pumpAndSettle();
    expect(queries.last.sort, BrowseSort.popular);
    expect(queries.last.genreId, isNull);

    await tester.tap(find.byKey(const ValueKey('filter-done')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('filter-done')), findsNothing);
    expect(tester.takeException(), isNull);
  }, variant: _variant);

  testWidgets('filter button shows active state', (tester) async {
    useSurface(tester);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    await openLibrary(tester);
    await tester.tap(find.byKey(const ValueKey('library-filter')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('sort-BrowseSort.newest')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('filter-done')));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Filter, active'), findsOneWidget);
  }, variant: _variant);

  testWidgets('title collapses while the pinned row stays', (tester) async {
    useSurface(tester);
    await tester.pumpWidget(testApp(browse: (_) => page(many())));
    await tester.pumpAndSettle();
    await openLibrary(tester);
    final title = find.descendant(
      of: find.byType(CustomScrollView),
      matching: find.text('Library'),
    );
    final before = tester.getTopLeft(title.first).dy;
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -500));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(title.first).dy, lessThan(before));
    expect(
      find.byKey(const ValueKey('library-search')).hitTestable(),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey('filter-all')).hitTestable(),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('library-type-Movies')).hitTestable(),
      findsOneWidget,
    );
  }, variant: _variant);

  testWidgets('tapping the active Library tab scrolls to the top', (
    tester,
  ) async {
    useSurface(tester);
    await tester.pumpWidget(testApp(browse: (_) => page(many())));
    await tester.pumpAndSettle();
    await openLibrary(tester);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -500));
    await tester.pumpAndSettle();
    final position = tester.state<ScrollableState>(scrollable.first).position;
    expect(position.pixels, greaterThan(0));

    await tester.tap(tab);
    await tester.pumpAndSettle();
    expect(position.pixels, 0);
  }, variant: _variant);

  testWidgets('chips and segments fit text scale 2.0 on a small phone', (
    tester,
  ) async {
    useSurface(tester, textScale: 2);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    await openLibrary(tester);
    expect(find.byKey(const ValueKey('library-type-Shows')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('filter-all')).hitTestable(),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  }, variant: _variant);

  testWidgets('a first page shorter than the viewport loads more', (
    tester,
  ) async {
    useSurface(tester);
    var loads = 0;
    await tester.pumpWidget(
      testApp(
        browse: (_) => BrowsePage(titles: [fakeTitle(1)], hasMore: true),
        onLoadMore: () => loads++,
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Library'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(loads, greaterThan(0));
  }, variant: _variant);
}
