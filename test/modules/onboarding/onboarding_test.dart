import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:movies_app/modules/onboarding/widgets/pick_tile.dart';

import '../../support/fakes.dart';

void main() {
  setUpAll(loadFonts);

  final movies = [for (var i = 1; i <= 4; i++) fakeTitle(i)];
  final shows = [
    for (var i = 101; i <= 102; i++) fakeTitle(i, type: 'tv', name: 'Show $i'),
  ];
  final zodiac = fakeTitle(999, name: 'Zodiac');

  Widget app() => testApp(
    onboarded: false,
    picks: {'movie': movies, 'tv': shows},
    browse: (q) => page(q.query.startsWith('zod') ? [zodiac] : []),
  );

  bool selected(WidgetTester tester, String key) =>
      tester.widget<PickTile>(find.byKey(ValueKey(key))).selected;

  bool continueEnabled(WidgetTester tester) =>
      tester
          .widget<FilledButton>(
            find.descendant(
              of: find.byKey(const ValueKey('onboarding-continue')),
              matching: find.byType(FilledButton),
            ),
          )
          .onPressed !=
      null;

  testWidgets(
    'selection persists across tabs and search, Continue gates at 3',
    (tester) async {
      useSurface(tester);
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();

      expect(find.text('Pick 3 more to continue'), findsOneWidget);
      expect(continueEnabled(tester), isFalse);

      await tester.tap(find.byKey(const ValueKey('pick-movie-1')));
      await tester.tap(find.byKey(const ValueKey('pick-movie-2')));
      await tester.pump();
      expect(find.text('2 selected'), findsOneWidget);
      expect(find.text('Pick 1 more to continue'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('onboarding-type-Shows')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('pick-tv-101')));
      await tester.pump();
      expect(find.text('3 selected'), findsOneWidget);
      expect(continueEnabled(tester), isTrue);

      await tester.tap(find.byKey(const ValueKey('onboarding-type-Movies')));
      await tester.pumpAndSettle();
      expect(selected(tester, 'pick-movie-1'), isTrue);
      expect(selected(tester, 'pick-movie-3'), isFalse);

      // Search is debounced by 250 ms and reaches titles outside the picks.
      await tester.enterText(
        find.descendant(
          of: find.byKey(const ValueKey('onboarding-search')),
          matching: find.byType(TextField),
        ),
        'zod',
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byKey(const ValueKey('pick-movie-999')), findsNothing);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('pick-movie-999')));
      await tester.pump();
      expect(find.text('4 selected'), findsOneWidget);

      await tester.tap(find.byTooltip('Clear search'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(selected(tester, 'pick-movie-1'), isTrue);

      await tester.tap(find.byKey(const ValueKey('onboarding-continue')));
      await tester.pumpAndSettle();
      expect(FakeOnboarding.completedWith, {
        (id: 1, type: 'movie'),
        (id: 2, type: 'movie'),
        (id: 101, type: 'tv'),
        (id: 999, type: 'movie'),
      });
      expect(find.text('Discover'), findsOneWidget);
    },
  );

  testWidgets('save failure shows a friendly message', (tester) async {
    useSurface(tester);
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    for (final id in [1, 2, 3]) {
      await tester.tap(find.byKey(ValueKey('pick-movie-$id')));
    }
    await tester.pump();
    FakeOnboarding.failNext = true;
    await tester.tap(find.byKey(const ValueKey('onboarding-continue')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Could not save'), findsOneWidget);
    expect(find.textContaining('disk full'), findsNothing);
    expect(find.byKey(const ValueKey('onboarding-continue')), findsOneWidget);
  });

  testWidgets('layout survives text scale 2.0 on a small phone', (
    tester,
  ) async {
    useSurface(tester, textScale: 2);
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('pick-movie-1')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -200));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('pick-movie-1')));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
