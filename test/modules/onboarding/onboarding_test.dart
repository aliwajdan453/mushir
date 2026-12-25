import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:movies_app/core/design_system/components/primary_button.dart';
import 'package:movies_app/modules/onboarding/widgets/pick_tile.dart';
import 'package:movies_app/shared/titles/models/title_view.dart';

import '../../support/fakes.dart';

const _variant = TargetPlatformVariant({
  TargetPlatform.android,
  TargetPlatform.iOS,
});

void main() {
  setUpAll(loadFonts);

  final movies = [for (var i = 1; i <= 4; i++) fakeTitle(i)];
  final shows = [
    for (var i = 101; i <= 102; i++) fakeTitle(i, type: 'tv', name: 'Show $i'),
  ];
  final zodiac = fakeTitle(999, name: 'Zodiac');

  Widget app({Map<String, List<TitleView>>? recent}) => testApp(
    onboarded: false,
    picks: {'movie': movies, 'tv': shows},
    recent: recent,
    browse: (q) => page(q.query.startsWith('zod') ? [zodiac] : []),
  );

  Future<void> start(WidgetTester tester, Widget widget) async {
    await tester.pumpWidget(widget);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('onboarding-start')));
    await tester.pumpAndSettle();
  }

  bool selected(WidgetTester tester, String key) =>
      tester.widget<PickTile>(find.byKey(ValueKey(key))).selected;

  bool continueEnabled(WidgetTester tester) =>
      tester
          .widget<PrimaryButton>(
            find.byKey(const ValueKey('onboarding-continue')),
          )
          .onPressed !=
      null;

  Finder searchInput() => find.descendant(
    of: find.byKey(const ValueKey('onboarding-search')),
    matching: find.byType(EditableText),
  );

  Future<void> pick(WidgetTester tester, List<int> ids) async {
    for (final id in ids) {
      await tester.tap(find.byKey(ValueKey('pick-movie-$id')));
    }
    await tester.pump();
  }

  testWidgets('picking 3 enables Continue', (tester) async {
    useSurface(tester);
    await start(tester, app());
    expect(find.text('Pick 3 more to continue'), findsOneWidget);
    expect(continueEnabled(tester), isFalse);

    await pick(tester, [1, 2]);
    await tester.pumpAndSettle();
    expect(find.text('2 selected'), findsOneWidget);
    expect(find.text('Pick 1 more to continue'), findsOneWidget);
    expect(continueEnabled(tester), isFalse);

    await pick(tester, [3]);
    await tester.pumpAndSettle();
    expect(find.text('3 selected'), findsOneWidget);
    expect(continueEnabled(tester), isTrue);
    expect(find.byKey(const ValueKey('bar-movie-3')), findsOneWidget);

    await pick(tester, [3]);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('bar-movie-3')), findsNothing);
  }, variant: _variant);

  testWidgets('selection persists across tabs and search', (tester) async {
    useSurface(tester);
    await start(tester, app());

    await pick(tester, [1, 2]);
    await tester.tap(find.byKey(const ValueKey('onboarding-type-Shows')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('pick-tv-101')));
    await tester.pumpAndSettle();
    expect(find.text('3 selected'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('onboarding-type-Movies')));
    await tester.pumpAndSettle();
    expect(selected(tester, 'pick-movie-1'), isTrue);
    expect(selected(tester, 'pick-movie-3'), isFalse);

    // Search is debounced by 250 ms and reaches titles outside the picks.
    await tester.enterText(searchInput(), 'zod');
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const ValueKey('pick-movie-999')), findsNothing);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('pick-movie-999')));
    await tester.pumpAndSettle();
    expect(find.text('4 selected'), findsOneWidget);

    await tester.enterText(searchInput(), '');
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
  }, variant: _variant);

  testWidgets('save failure shows a friendly message', (tester) async {
    useSurface(tester);
    await start(tester, app());
    await pick(tester, [1, 2, 3]);
    FakeOnboarding.failNext = true;
    await tester.tap(find.byKey(const ValueKey('onboarding-continue')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Could not save'), findsOneWidget);
    expect(find.textContaining('disk full'), findsNothing);
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      expect(find.byType(SnackBar), findsNothing);
      await tester.tap(find.byKey(const Key('message-ok')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Could not save'), findsNothing);
    } else {
      expect(find.byType(SnackBar), findsOneWidget);
    }
    expect(find.byKey(const ValueKey('onboarding-continue')), findsOneWidget);
  }, variant: _variant);

  testWidgets('type and search stay pinned after scrolling', (tester) async {
    useSurface(tester);
    final many = [for (var i = 1; i <= 40; i++) fakeTitle(i)];
    await start(
      tester,
      testApp(onboarded: false, picks: {'movie': many, 'tv': shows}),
    );
    final search = find.byKey(const ValueKey('onboarding-search'));
    final before = tester.getTopLeft(search).dy;

    await tester.drag(find.byType(CustomScrollView), const Offset(0, -1200));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('pick-movie-1')), findsNothing);
    expect(search, findsOneWidget);
    expect(tester.getTopLeft(search).dy, lessThan(before));
    expect(tester.getTopLeft(search).dy, lessThan(200));
    expect(
      find.byKey(const ValueKey('onboarding-type-Shows')).hitTestable(),
      findsOneWidget,
    );
  }, variant: _variant);

  testWidgets('toggling a tile rebuilds only that tile', (tester) async {
    useSurface(tester);
    await start(tester, app());

    final rebuilt = <Key?>[];
    debugOnRebuildDirtyWidget = (element, _) {
      if (element.widget is PickTile) rebuilt.add(element.widget.key);
    };
    addTearDown(() => debugOnRebuildDirtyWidget = null);

    await tester.tap(find.byKey(const ValueKey('pick-movie-2')));
    await tester.pump();
    expect(rebuilt, isNotEmpty);
    expect(rebuilt.toSet(), {const ValueKey('pick-movie-2')});
  }, variant: _variant);

  testWidgets('layout survives text scale 2.0 on a small phone', (
    tester,
  ) async {
    useSurface(tester, textScale: 2);
    await start(tester, app());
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
  }, variant: _variant);

  testWidgets('intro comes first and Get started opens the picker', (
    tester,
  ) async {
    useSurface(tester);
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    expect(find.text('Welcome to Mushir'), findsOneWidget);
    expect(find.text('Which ones did you like?'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('onboarding-start')));
    await tester.pumpAndSettle();
    expect(find.text('Which ones did you like?'), findsOneWidget);
    expect(find.byKey(const ValueKey('onboarding-skip')), findsOneWidget);
  }, variant: _variant);

  testWidgets('intro button stays reachable at text scale 2.0', (tester) async {
    useSurface(tester, textScale: 2);
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    final button = find.byKey(const ValueKey('onboarding-start'));
    expect(tester.getBottomLeft(button).dy, lessThanOrEqualTo(667));
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Which ones did you like?'), findsOneWidget);
  }, variant: _variant);

  testWidgets('both sections show and duplicates appear only under new', (
    tester,
  ) async {
    useSurface(tester);
    await start(
      tester,
      app(
        recent: {
          'movie': [movies[0], fakeTitle(50, name: 'Fresh')],
        },
      ),
    );
    expect(find.text('New releases'), findsOneWidget);
    expect(find.byKey(const ValueKey('pick-movie-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('pick-movie-50')), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Highly rated'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Highly rated'), findsOneWidget);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 3000));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('pick-movie-50')));
    await tester.tap(find.byKey(const ValueKey('pick-movie-1')));
    for (final id in [2, 3]) {
      final tile = find.byKey(ValueKey('pick-movie-$id'));
      await tester.scrollUntilVisible(
        tile,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -120));
      await tester.pumpAndSettle();
      await tester.tap(tile);
    }
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('onboarding-continue')));
    await tester.pumpAndSettle();
    expect(FakeOnboarding.completedWith, {
      (id: 50, type: 'movie'),
      (id: 1, type: 'movie'),
      (id: 2, type: 'movie'),
      (id: 3, type: 'movie'),
    });
  }, variant: _variant);

  testWidgets('no recent releases hides the New releases heading', (
    tester,
  ) async {
    useSurface(tester);
    await start(tester, app());
    expect(find.text('New releases'), findsNothing);
    expect(find.text('Highly rated'), findsOneWidget);
    expect(find.byKey(const ValueKey('pick-movie-1')), findsOneWidget);
  }, variant: _variant);
}
