import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:movies_app/core/design_system/components/pressable.dart';
import 'package:movies_app/core/design_system/components/segmented_tabs.dart';
import 'package:movies_app/core/design_system/foundations/app_theme.dart';
import 'package:movies_app/modules/discover/widgets/deck_card.dart';
import 'package:movies_app/modules/discover/widgets/swipe_deck.dart';
import 'package:movies_app/shared/titles/models/title_view.dart';

import '../../support/fakes.dart';

Finder _card(int id) =>
    find.byWidgetPredicate((w) => w is DeckCard && w.title.id == id);

Widget _deckApp(
  ValueNotifier<List<TitleView>> titles, {
  required TitleAction onWatchlist,
}) {
  return MaterialApp(
    theme: buildAppTheme(),
    home: Scaffold(
      body: ValueListenableBuilder<List<TitleView>>(
        valueListenable: titles,
        builder: (context, list, _) => SwipeDeck(
          titles: list,
          onWatched: (_) async {},
          onNotInterested: (_) async {},
          onWatchlist: onWatchlist,
          onRate: (_) {},
          onOpen: (_) {},
        ),
      ),
    ),
  );
}

void main() {
  setUpAll(loadFonts);

  Future<void> failToSave(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('deck-watched')));
    for (var i = 0; i < 40 && find.byType(SnackBar).evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('watched button marks the card without a snackbar', (
    tester,
  ) async {
    useSurface(tester);
    final marks = FakeMarks();
    await tester.pumpWidget(testApp(marks: marks));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('deck-watched')));
    await tester.pumpAndSettle();
    expect(marks.log, ['watched:movie:1:true']);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('pass button marks not interested without a snackbar', (
    tester,
  ) async {
    useSurface(tester);
    final marks = FakeMarks();
    await tester.pumpWidget(testApp(marks: marks));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('deck-pass')));
    await tester.pumpAndSettle();
    expect(marks.log, ['pass:movie:1:true']);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('an error snackbar goes away after 5 seconds', (tester) async {
    useSurface(tester);
    await tester.pumpWidget(
      testApp(marks: FakeMarks(failWith: StateError('x'))),
    );
    await tester.pumpAndSettle();
    await failToSave(tester);
    expect(find.text('Could not save that. Try again.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    expect(find.byType(SnackBar), findsOneWidget);
    // Past 5 s plus the exit animation.
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('a snackbar does not carry over to the detail screen', (
    tester,
  ) async {
    useSurface(tester);
    await tester.pumpWidget(
      testApp(marks: FakeMarks(failWith: StateError('x'))),
    );
    await tester.pumpAndSettle();
    await failToSave(tester);
    expect(find.byType(SnackBar), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('deck-top-movie-1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('detail-back')), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('finished deck shows its empty state', (tester) async {
    useSurface(tester);
    await tester.pumpWidget(testApp(deck: []));
    await tester.pumpAndSettle();
    expect(find.text('You have seen everything here'), findsOneWidget);
    expect(find.text('Open library'), findsOneWidget);
  });

  testWidgets('deck fits text scale 2.0 on a small phone', (tester) async {
    useSurface(tester, textScale: 2);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('home fits a large phone at text scale 2.0', (tester) async {
    useSurface(tester, size: const Size(440, 956), textScale: 2);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Library'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('rating with a reason logs rateAndReview', (tester) async {
    useSurface(tester);
    final marks = FakeMarks();
    await tester.pumpWidget(testApp(marks: marks));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('deck-rate')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('star-2')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('review-field')), 'Dull');
    await tester.tap(find.byKey(const ValueKey('rating-save')));
    await tester.pumpAndSettle();
    expect(marks.log, ['review:movie:1:2:Dull']);
  });

  testWidgets('dismissing the rating sheet logs nothing', (tester) async {
    useSurface(tester);
    final marks = FakeMarks();
    await tester.pumpWidget(testApp(marks: marks));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('deck-rate')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('star-2')));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(marks.log, isEmpty);
  });

  testWidgets('iOS: a failed save shows the alert and OK closes it', (
    tester,
  ) async {
    useSurface(tester);
    await tester.pumpWidget(
      testApp(marks: FakeMarks(failWith: StateError('x'))),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('deck-watched')));
    await tester.pumpAndSettle();
    expect(find.text('Could not save that. Try again.'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
    await tester.tap(find.byKey(const Key('message-ok')));
    await tester.pumpAndSettle();
    expect(find.text('Could not save that. Try again.'), findsNothing);
  }, variant: const TargetPlatformVariant({TargetPlatform.iOS}));

  group('swipe deck on both platforms', () {
    const platforms = TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
    });

    testWidgets('the type control clears the status bar', (tester) async {
      useSurface(tester);
      tester.view.padding = FakeViewPadding(
        top: 24 * tester.view.devicePixelRatio,
      );
      addTearDown(tester.view.resetPadding);
      await tester.pumpWidget(testApp());
      await tester.pumpAndSettle();
      final control = tester.getRect(find.byType(SegmentedTabs<String>));
      expect(control.top, greaterThanOrEqualTo(24 + 8));
      expect(control.bottom, lessThan(tester.getRect(_card(1)).top));
    }, variant: platforms);

    testWidgets('dragging rebuilds neither card', (tester) async {
      useSurface(tester);
      var builds = 0;
      debugOnRebuildDirtyWidget = (element, _) {
        if (element.widget is DeckCard) builds++;
      };
      addTearDown(() => debugOnRebuildDirtyWidget = null);
      await tester.pumpWidget(testApp());
      await tester.pumpAndSettle();
      expect(builds, greaterThan(0), reason: 'the counter works');
      builds = 0;

      final gesture = await tester.startGesture(tester.getCenter(_card(1)));
      for (var i = 0; i < 6; i++) {
        await gesture.moveBy(const Offset(12, 2));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await gesture.up();
      await tester.pumpAndSettle();
      expect(builds, 0);
    }, variant: platforms);

    testWidgets('a small drag settles back', (tester) async {
      useSurface(tester);
      final marks = FakeMarks();
      await tester.pumpWidget(testApp(marks: marks));
      await tester.pumpAndSettle();
      final start = tester.getCenter(_card(1));

      final gesture = await tester.startGesture(start);
      await gesture.moveBy(const Offset(30, 0));
      await tester.pump(const Duration(milliseconds: 16));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(marks.log, isEmpty);
      expect(tester.getCenter(_card(1)).dx, closeTo(start.dx, 0.5));
    }, variant: platforms);

    testWidgets('a drag past the threshold commits', (tester) async {
      useSurface(tester);
      final marks = FakeMarks();
      await tester.pumpWidget(testApp(marks: marks));
      await tester.pumpAndSettle();

      final gesture = await tester.startGesture(tester.getCenter(_card(1)));
      for (var i = 0; i < 10; i++) {
        await gesture.moveBy(const Offset(30, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await gesture.up();
      await tester.pumpAndSettle();
      expect(marks.log, ['watched:movie:1:true']);
    }, variant: platforms);

    testWidgets('watchlist marks the top title and shows the next', (
      tester,
    ) async {
      useSurface(tester);
      final marks = FakeMarks();
      final titles = ValueNotifier<List<TitleView>>([
        fakeTitle(1),
        fakeTitle(2),
      ]);
      addTearDown(titles.dispose);
      await tester.pumpWidget(
        _deckApp(
          titles,
          onWatchlist: (t) async {
            marks.log.add('watchlist:${t.type}:${t.id}:true');
            titles.value = titles.value.skip(1).toList();
          },
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('deck-watchlist')));
      await tester.pumpAndSettle();
      expect(marks.log, ['watchlist:movie:1:true']);
      expect(find.byKey(const ValueKey('deck-top-movie-2')), findsOneWidget);
    }, variant: platforms);

    testWidgets('watchlist through the page logs the right title', (
      tester,
    ) async {
      useSurface(tester);
      final marks = FakeMarks();
      await tester.pumpWidget(testApp(marks: marks));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('deck-watchlist')));
      await tester.pumpAndSettle();
      expect(marks.log, ['watchlist:movie:1:true']);
    }, variant: platforms);

    testWidgets('a failed watchlist restores the card and tells the user', (
      tester,
    ) async {
      useSurface(tester);
      await tester.pumpWidget(
        testApp(marks: FakeMarks(failWith: StateError('x'))),
      );
      await tester.pumpAndSettle();
      final start = tester.getCenter(_card(1));
      await tester.tap(find.byKey(const ValueKey('deck-watchlist')));
      await tester.pumpAndSettle();
      expect(find.text('Could not save that. Try again.'), findsOneWidget);
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        expect(find.byKey(const Key('message-ok')), findsOneWidget);
      } else {
        expect(find.byType(SnackBar), findsOneWidget);
      }
      expect(tester.getCenter(_card(1)).dy, closeTo(start.dy, 0.5));
    }, variant: platforms);

    testWidgets('a double tap on watchlist marks one title', (tester) async {
      useSurface(tester);
      final marks = FakeMarks();
      await tester.pumpWidget(testApp(marks: marks));
      await tester.pumpAndSettle();
      final button = find.byKey(const ValueKey('deck-watchlist'));
      await tester.tap(button);
      await tester.pump(const Duration(milliseconds: 30));
      await tester.tap(button, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(marks.log, ['watchlist:movie:1:true']);
    }, variant: platforms);

    testWidgets('a vertical drag up does not commit', (tester) async {
      useSurface(tester);
      final marks = FakeMarks();
      await tester.pumpWidget(testApp(marks: marks));
      await tester.pumpAndSettle();
      final start = tester.getCenter(_card(1));
      final gesture = await tester.startGesture(start);
      for (var i = 0; i < 10; i++) {
        await gesture.moveBy(const Offset(0, -30));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await gesture.up();
      await tester.pumpAndSettle();
      expect(marks.log, isEmpty);
      expect(tester.getCenter(_card(1)).dy, closeTo(start.dy, 0.5));
    }, variant: platforms);

    testWidgets('the exit animation rebuilds no card', (tester) async {
      useSurface(tester);
      var builds = 0;
      await tester.pumpWidget(testApp());
      await tester.pumpAndSettle();
      debugOnRebuildDirtyWidget = (element, _) {
        if (element.widget is DeckCard) builds++;
      };
      addTearDown(() => debugOnRebuildDirtyWidget = null);
      await tester.tap(find.byKey(const ValueKey('deck-watchlist')));
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(builds, 0);
      await tester.pumpAndSettle();
    }, variant: platforms);

    testWidgets('watchlist works with reduced motion', (tester) async {
      useSurface(tester);
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      final marks = FakeMarks();
      await tester.pumpWidget(testApp(marks: marks));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('deck-watchlist')));
      await tester.pump();
      expect(marks.log, ['watchlist:movie:1:true']);
      await tester.pumpAndSettle();
    }, variant: platforms);

    for (final scale in [1.0, 2.0]) {
      testWidgets('four buttons fit at 375x667, text scale $scale', (
        tester,
      ) async {
        useSurface(tester, textScale: scale);
        await tester.pumpWidget(testApp());
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        var previousRight = 0.0;
        for (final key in ['pass', 'watchlist', 'rate', 'watched']) {
          final rect = tester.getRect(
            find.descendant(
              of: find.byKey(ValueKey('deck-$key')),
              matching: find.byType(Pressable),
            ),
          );
          expect(rect.width, greaterThanOrEqualTo(48));
          expect(rect.height, greaterThanOrEqualTo(48));
          expect(rect.left, greaterThanOrEqualTo(previousRight));
          expect(rect.right, lessThanOrEqualTo(375));
          previousRight = rect.right;
        }
      }, variant: platforms);
    }

    testWidgets('fits text scale 2.0 at 375x667', (tester) async {
      useSurface(tester, textScale: 2);
      await tester.pumpWidget(testApp());
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('discover-type-Movies')), findsOne);
    }, variant: platforms);
  });

  testWidgets('the next card keeps its element when it becomes the top', (
    tester,
  ) async {
    useSurface(tester);
    final titles = ValueNotifier<List<TitleView>>([
      fakeTitle(1),
      fakeTitle(2),
      fakeTitle(3),
    ]);
    addTearDown(titles.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          body: ValueListenableBuilder<List<TitleView>>(
            valueListenable: titles,
            builder: (context, list, _) => SwipeDeck(
              titles: list,
              onWatched: (_) async {},
              onNotInterested: (_) async {},
              onWatchlist: (_) async {},
              onRate: (_) {},
              onOpen: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final before = tester.element(_card(2));
    titles.value = titles.value.sublist(1);
    await tester.pump();
    expect(tester.element(_card(2)), same(before));
    expect(find.byKey(const ValueKey('deck-top-movie-2')), findsOneWidget);
  });
}
