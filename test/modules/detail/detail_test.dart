import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:movies_app/core/design_system/components/app_overlay_bar.dart';
import 'package:movies_app/core/design_system/foundations/app_colors.dart';
import 'package:movies_app/core/design_system/foundations/app_icons.dart';
import 'package:movies_app/core/router/app_navigator.dart';
import 'package:movies_app/modules/detail/providers/title_detail_providers.dart';
import 'package:movies_app/modules/detail/views/detail_page.dart';
import 'package:movies_app/shared/titles/models/title_view.dart';
import 'package:movies_app/shared/titles/navigation/open_title.dart';

import '../../support/fakes.dart';

const _platforms = TargetPlatformVariant({
  TargetPlatform.iOS,
  TargetPlatform.android,
});

bool get _ios => defaultTargetPlatform == TargetPlatform.iOS;

IconData _glyph(AppIconData icon) => _ios ? icon.cupertino : icon.material;

void main() {
  setUpAll(loadFonts);

  Widget detail({TitleView? title, List<RelatedTitle> related = const []}) =>
      testApp(
        home: const DetailPage(id: 7, type: 'movie', heroTag: 'x'),
        titleById: titleByIdProvider.overrideWith((ref, arg) => title),
        related: relatedTitlesProvider.overrideWith((ref, arg) => related),
      );

  testWidgets('a title with every optional field missing renders', (
    tester,
  ) async {
    useSurface(tester);
    await tester.pumpWidget(detail(title: bareTitle()));
    await tester.pumpAndSettle();
    expect(find.text('Bare'), findsWidgets);
    expect(find.text('More like this'), findsNothing);
    expect(find.textContaining('votes'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('unknown title shows not found', (tester) async {
    useSurface(tester);
    await tester.pumpWidget(detail());
    await tester.pumpAndSettle();
    expect(find.text('Title not found'), findsOneWidget);
  });

  testWidgets(
    'full title with related rail at text scale 2.0',
    variant: _platforms,
    (tester) async {
      useSurface(tester, textScale: 2);
      final full =
          fakeTitle(
            7,
            name: 'A Fairly Long Title That Wraps Over Several Lines',
            overview: List.filled(
              40,
              'A long sentence about the plot.',
            ).join(' '),
          ).copyWith(
            originalTitle: 'Un titre original très long',
            tagline: 'A tagline',
            runtime: 134,
            cast: ['One', 'Two', 'Three'],
            directors: ['Someone'],
            countries: ['United States of America'],
            status: 'Released',
          );
      await tester.pumpWidget(
        detail(
          title: full,
          related: [
            const RelatedTitle(
              id: 1,
              type: 'movie',
              title: 'In library',
              inCatalog: true,
              watched: true,
            ),
            const RelatedTitle(id: 2, type: 'movie', title: 'Outside'),
          ],
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Un titre original très long'), findsOneWidget);
      expect(find.textContaining('2h 14m'), findsOneWidget);
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -2000));
      await tester.pumpAndSettle();
      expect(find.text('More like this'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('rating a title calls the marks notifier', (tester) async {
    useSurface(tester);
    final marks = FakeMarks();
    await tester.pumpWidget(
      testApp(
        marks: marks,
        home: const DetailPage(id: 7, type: 'movie', heroTag: 'x'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('star-4')));
    await tester.tap(find.byKey(const ValueKey('star-4')));
    await tester.pump();
    expect(marks.log, contains('rating:movie:7:4'));
  });

  Widget withMarks(FakeMarks marks, TitleView title) => testApp(
    marks: marks,
    home: const DetailPage(id: 7, type: 'movie', heroTag: 'x'),
    titleById: titleByIdProvider.overrideWith((ref, arg) => title),
  );

  testWidgets('watchlist and favorite toggles log', variant: _platforms, (
    tester,
  ) async {
    useSurface(tester);
    final marks = FakeMarks();
    await tester.pumpWidget(withMarks(marks, fakeTitle(7)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('detail-watchlist')));
    await tester.tap(find.byKey(const ValueKey('detail-favorite')));
    await tester.pump();
    expect(marks.log, ['watchlist:movie:7:true', 'favorite:movie:7:true']);
  });

  testWidgets('watchlist is disabled when watched', variant: _platforms, (
    tester,
  ) async {
    useSurface(tester);
    final marks = FakeMarks();
    await tester.pumpWidget(withMarks(marks, fakeTitle(7, watched: true)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('detail-watchlist')));
    await tester.pump();
    expect(marks.log, isEmpty);
    final node = tester.getSemantics(
      find.byKey(const ValueKey('detail-watchlist')),
    );
    expect(node.flagsCollection.isEnabled, ui.Tristate.isFalse);
  });

  testWidgets(
    'review card shows text and opens the sheet',
    variant: _platforms,
    (tester) async {
      useSurface(tester);
      final marks = FakeMarks();
      await tester.pumpWidget(
        withMarks(marks, fakeTitle(7, rating: 2, review: 'Too slow')),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const ValueKey('detail-review')));
      expect(find.text('Too slow'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('detail-review')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('review-field')), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('review-field')),
        'Dull',
      );
      await tester.tap(find.byKey(const ValueKey('rating-save')));
      await tester.pumpAndSettle();
      expect(marks.log, ['review:movie:7:2:Dull']);
    },
  );

  testWidgets('review card without text shows the prompt', (tester) async {
    useSurface(tester);
    await tester.pumpWidget(withMarks(FakeMarks(), fakeTitle(7, rating: 5)));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('detail-review')));
    expect(find.text('What did you like? (optional)'), findsOneWidget);
  });

  testWidgets(
    'list icons expose label and selected state',
    variant: _platforms,
    (tester) async {
      useSurface(tester);
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        withMarks(FakeMarks(), fakeTitle(7, watchlisted: true, favorite: true)),
      );
      await tester.pumpAndSettle();
      for (final entry in {
        'Watchlist': 'detail-watchlist',
        'Favorite': 'detail-favorite',
      }.entries) {
        final node = tester.getSemantics(find.byKey(ValueKey(entry.value)));
        expect(node.label, entry.key);
        expect(node.flagsCollection.isSelected, ui.Tristate.isTrue);
      }
      handle.dispose();
    },
  );

  testWidgets('icons are filled when set', variant: _platforms, (tester) async {
    useSurface(tester);
    await tester.pumpWidget(
      withMarks(FakeMarks(), fakeTitle(7, watchlisted: true, favorite: true)),
    );
    await tester.pumpAndSettle();
    expect(find.byIcon(_glyph(AppIcons.watchlistFilled)), findsOneWidget);
    expect(find.byIcon(_glyph(AppIcons.favoriteFilled)), findsOneWidget);
  });

  testWidgets('icons are outlined when not set', variant: _platforms, (
    tester,
  ) async {
    useSurface(tester);
    await tester.pumpWidget(withMarks(FakeMarks(), fakeTitle(7)));
    await tester.pumpAndSettle();
    expect(find.byIcon(_glyph(AppIcons.watchlist)), findsOneWidget);
    expect(find.byIcon(_glyph(AppIcons.favorite)), findsOneWidget);
  });

  testWidgets(
    'icons stay on screen and tappable after scrolling',
    variant: _platforms,
    (tester) async {
      useSurface(tester);
      final marks = FakeMarks();
      await tester.pumpWidget(withMarks(marks, fakeTitle(7)));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -3000));
      await tester.pumpAndSettle();
      final box = tester.getRect(find.byKey(const ValueKey('detail-favorite')));
      expect(box.top, greaterThanOrEqualTo(0));
      await tester.tap(find.byKey(const ValueKey('detail-favorite')));
      await tester.pump();
      expect(marks.log, ['favorite:movie:7:true']);
    },
  );

  for (final scale in [1.0, 2.0]) {
    testWidgets(
      'bar title and buttons do not overlap at text scale $scale',
      variant: _platforms,
      (tester) async {
        useSurface(tester, textScale: scale);
        final long = fakeTitle(
          7,
          name: 'A Fairly Long Title That Wraps Over Several Lines',
        );
        await tester.pumpWidget(withMarks(FakeMarks(), long));
        await tester.pumpAndSettle();
        await tester.drag(find.byType(CustomScrollView), const Offset(0, -600));
        await tester.pumpAndSettle();
        final back = tester.getRect(find.byKey(const ValueKey('detail-back')));
        final watch = tester.getRect(
          find.byKey(const ValueKey('detail-watchlist')),
        );
        final fav = tester.getRect(
          find.byKey(const ValueKey('detail-favorite')),
        );
        final title = tester.getRect(
          find.descendant(
            of: find.byType(AppOverlayBar),
            matching: find.text(long.title),
          ),
        );
        expect(back.overlaps(watch), isFalse);
        expect(watch.overlaps(fav), isFalse);
        expect(title.overlaps(back), isFalse);
        expect(title.overlaps(watch), isFalse);
        expect(title.overlaps(fav), isFalse);
        expect(fav.right, lessThanOrEqualTo(375));
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('dragging in the middle of the bar scrolls the page', (
    tester,
  ) async {
    useSurface(tester);
    await tester.pumpWidget(withMarks(FakeMarks(), fakeTitle(7)));
    await tester.pumpAndSettle();
    final scroll = tester.state<ScrollableState>(find.byType(Scrollable).first);
    await tester.dragFrom(const Offset(187, 30), const Offset(0, -200));
    await tester.pumpAndSettle();
    expect(scroll.position.pixels, greaterThan(0));
  });

  testWidgets(
    'bar title shows only after the backdrop scrolls away',
    variant: _platforms,
    (tester) async {
      useSurface(tester, size: const Size(375, 360));
      await tester.pumpWidget(detail(title: fakeTitle(7)));
      await tester.pumpAndSettle();
      final inBar = find.descendant(
        of: find.byType(AppOverlayBar),
        matching: find.text('Title 7'),
      );
      double opacity() => tester
          .widget<FadeTransition>(
            find
                .ancestor(of: inBar, matching: find.byType(FadeTransition))
                .first,
          )
          .opacity
          .value;
      expect(opacity(), 0);
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -600));
      await tester.pumpAndSettle();
      expect(opacity(), 1);
    },
  );

  testWidgets('status bar icons are light over artwork, dark after reveal', (
    tester,
  ) async {
    useSurface(tester, size: const Size(375, 360));
    await tester.pumpWidget(detail(title: fakeTitle(7)));
    await tester.pumpAndSettle();
    SystemUiOverlayStyle style() => tester
        .widget<AnnotatedRegion<SystemUiOverlayStyle>>(
          find.byType(AnnotatedRegion<SystemUiOverlayStyle>).first,
        )
        .value;
    expect(style(), SystemUiOverlayStyle.light);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(style(), SystemUiOverlayStyle.dark);
  });

  testWidgets('back button pops the page', variant: _platforms, (tester) async {
    useSurface(tester);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(
      tester.element(find.byType(Navigator)),
    );
    unawaited(
      container
          .read(appNavigatorProvider)
          .openTitle(id: 7, type: 'movie', heroTag: 'x'),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('detail-back')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('detail-back')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('detail-back')), findsNothing);
  });

  testWidgets(
    'iOS edge swipe pops the page',
    variant: const TargetPlatformVariant({TargetPlatform.iOS}),
    (tester) async {
      useSurface(tester);
      await tester.pumpWidget(testApp());
      await tester.pumpAndSettle();
      final container = ProviderScope.containerOf(
        tester.element(find.byType(Navigator)),
      );
      unawaited(
        container
            .read(appNavigatorProvider)
            .openTitle(id: 7, type: 'movie', heroTag: 'x'),
      );
      await tester.pumpAndSettle();
      final gesture = await tester.startGesture(const Offset(5, 300));
      for (var i = 0; i < 4; i++) {
        await gesture.moveBy(const Offset(100, 0));
        await tester.pump();
      }
      await gesture.up();
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('detail-back')), findsNothing);
    },
  );

  testWidgets(
    'overscroll leaves no gap above the backdrop',
    variant: _platforms,
    (tester) async {
      useSurface(tester);
      await tester.pumpWidget(detail(title: fakeTitle(7)));
      await tester.pumpAndSettle();
      final gesture = await tester.startGesture(const Offset(200, 300));
      await gesture.moveBy(const Offset(0, 150));
      await tester.pump();
      final art = find.byWidgetPredicate(
        (w) => w is ColoredBox && w.color == AppColors.backdropFallback,
      );
      if (_ios) expect(tester.getTopLeft(art).dy, lessThanOrEqualTo(0));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('a failed mark reports natively', variant: _platforms, (
    tester,
  ) async {
    useSurface(tester);
    await tester.pumpWidget(
      testApp(
        marks: FakeMarks(failWith: StateError('disk full')),
        home: const DetailPage(id: 7, type: 'movie', heroTag: 'x'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('detail-watched')));
    await tester.pumpAndSettle();
    if (_ios) {
      expect(find.byKey(const Key('message-ok')), findsOneWidget);
    } else {
      expect(find.byType(SnackBar), findsOneWidget);
    }
  });

  testWidgets('mark buttons share the row equally', (tester) async {
    useSurface(tester, textScale: 2);
    await tester.pumpWidget(
      testApp(
        home: const DetailPage(id: 1, type: 'movie', heroTag: 'h'),
      ),
    );
    await tester.pumpAndSettle();
    final watched = tester.getSize(
      find.byKey(const ValueKey('detail-watched')),
    );
    final pass = tester.getSize(find.byKey(const ValueKey('detail-pass')));
    expect(watched, pass);
    expect(watched.width, greaterThan(140));
  });
}
