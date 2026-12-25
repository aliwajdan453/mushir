import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:movies_app/shared/titles/models/browse_query.dart';

import '../../support/fakes.dart';

void main() {
  setUpAll(loadFonts);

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

  testWidgets('redo onboarding returns to the picks screen', (tester) async {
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
    expect(find.text('What have you already watched?'), findsOneWidget);
    expect(BrowseSort.values, isNotEmpty);
  });

  testWidgets('library fits text scale 2.0 on a small phone', (tester) async {
    useSurface(tester, textScale: 2);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    await openLibrary(tester);
    expect(tester.takeException(), isNull);
  });
}
