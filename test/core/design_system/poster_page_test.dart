import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:movies_app/core/router/app_navigator.dart';
import 'package:movies_app/modules/detail/providers/title_detail_providers.dart';
import 'package:movies_app/shared/titles/navigation/open_title.dart';
import 'package:movies_app/shared/titles/widgets/masonry_delegate.dart';
import 'package:movies_app/shared/titles/widgets/title_grid.dart';

import '../../support/fakes.dart';

void main() {
  setUpAll(loadFonts);

  const shuttle = ValueKey('poster-hero-shuttle');
  const tile = ValueKey('tile-movie-1');
  const backButton = ValueKey('detail-back');
  const android = TargetPlatformVariant({TargetPlatform.android});
  const ios = TargetPlatformVariant({TargetPlatform.iOS});

  final home = Builder(
    builder: (context) => Scaffold(
      body: CustomScrollView(
        slivers: [
          Consumer(
            builder: (context, ref, _) => TitleGrid(
              titles: [for (var i = 1; i <= 9; i++) fakeTitle(i)],
              hasMore: false,
              heroPrefix: 'grid',
              onOpen: (t) => unawaited(
                ref
                    .read(appNavigatorProvider)
                    .openTitle(
                      id: t.id,
                      type: t.type,
                      heroTag: 'grid-${t.type}-${t.id}',
                      seed: t,
                    ),
              ),
            ),
          ),
        ],
      ),
    ),
  );

  Future<void> start(WidgetTester tester) async {
    useSurface(tester);
    await tester.pumpWidget(testApp(home: home));
    await tester.pumpAndSettle();
  }

  double opacityOfDetail(WidgetTester tester) {
    final fade = find
        .ancestor(
          of: find.byKey(const ValueKey('detail-movie-1')),
          matching: find.byType(FadeTransition),
        )
        .first;
    return tester.widget<FadeTransition>(fade).opacity.value;
  }

  testWidgets('masonry grid has tiles of different heights', (tester) async {
    await start(tester);
    final heights = {
      for (var i = 1; i <= 3; i++)
        tester.getSize(find.byKey(ValueKey('tile-movie-$i'))).height,
    };
    expect(heights.length, 3);
    expect(const PosterMasonryDelegate(), isA<SliverGridDelegate>());
  });

  testWidgets(
    'push fades the detail in, the page below stays put, hero flies',
    (tester) async {
      await start(tester);
      final before = tester.getTopLeft(find.byKey(tile));
      await tester.tap(find.byKey(tile));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      expect(tester.getTopLeft(find.byKey(tile)), before);
      final mid = opacityOfDetail(tester);
      expect(mid, inExclusiveRange(0, 1));
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('detail-movie-1'))),
        Offset.zero,
      );
      expect(find.byKey(shuttle), findsOneWidget);
      await tester.pumpAndSettle();
      expect(opacityOfDetail(tester), 1);
      expect(tester.getTopLeft(find.byKey(tile, skipOffstage: false)), before);
    },
  );

  testWidgets('pop fades out without sliding, hero flies back', (tester) async {
    await start(tester);
    final before = tester.getTopLeft(find.byKey(tile));
    await tester.tap(find.byKey(tile));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(backButton));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.getTopLeft(find.byKey(tile)), before);
    expect(
      tester.getTopLeft(find.byKey(const ValueKey('detail-movie-1'))),
      Offset.zero,
    );
    expect(opacityOfDetail(tester), inExclusiveRange(0, 1));
    expect(find.byKey(shuttle), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.byKey(backButton), findsNothing);
  });

  testWidgets('a scrolled detail pops with no hero flight', (tester) async {
    useSurface(tester, size: const Size(375, 320));
    await tester.pumpWidget(
      testApp(
        home: home,
        titleById: titleByIdProvider.overrideWith(
          (ref, arg) => fakeTitle(arg.$1, overview: 'word ' * 2000),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(tile));
    await tester.pumpAndSettle();
    await tester.drag(
      find.byKey(const ValueKey('detail-movie-1')),
      const Offset(0, -900),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(backButton));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byKey(shuttle), findsNothing);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('back works on Android', variant: android, (tester) async {
    await start(tester);
    await tester.tap(find.byKey(tile));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(backButton));
    await tester.pumpAndSettle();
    expect(find.byKey(backButton), findsNothing);
    expect(find.byKey(tile), findsOneWidget);
  });

  group('iOS swipe', () {
    testWidgets(
      'drags the page with the finger and does not fade',
      variant: ios,
      (tester) async {
        await start(tester);
        await tester.tap(find.byKey(tile));
        await tester.pumpAndSettle();
        final detail = find.byKey(const ValueKey('detail-movie-1'));
        final gesture = await tester.startGesture(const Offset(5, 300));
        // The first move only starts the drag.
        for (var i = 0; i < 3; i++) {
          await gesture.moveBy(const Offset(100, 0));
          await tester.pump();
        }
        expect(tester.getTopLeft(detail).dx, greaterThan(150));
        expect(opacityOfDetail(tester), 1);
        expect(find.byKey(shuttle), findsNothing);
        await gesture.up();
        await tester.pumpAndSettle();
        expect(find.byKey(backButton), findsNothing);
        expect(find.byKey(tile), findsOneWidget);
      },
    );

    testWidgets('a cancelled swipe returns to the detail', variant: ios, (
      tester,
    ) async {
      await start(tester);
      await tester.tap(find.byKey(tile));
      await tester.pumpAndSettle();
      final detail = find.byKey(const ValueKey('detail-movie-1'));
      final gesture = await tester.startGesture(const Offset(5, 300));
      await gesture.moveBy(const Offset(60, 0));
      await tester.pump();
      await gesture.moveBy(const Offset(-50, 0));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();
      expect(find.byKey(backButton), findsOneWidget);
      expect(tester.getTopLeft(detail), Offset.zero);
      expect(opacityOfDetail(tester), 1);
    });
  });

  testWidgets('reduced motion has no hero', (tester) async {
    useSurface(tester);
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(testApp(home: home));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(tile));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(Hero), findsNothing);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
