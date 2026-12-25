import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:movies_app/modules/discover/widgets/deck_card.dart';

import '../support/fakes.dart';
import '../support/haptics.dart';

class _FailingRate extends FakeMarks {
  @override
  Future<void> rateAndReview(
    int id,
    String type, {
    required int? rating,
    required String? review,
  }) async => throw StateError('disk full');
}

void main() {
  setUpAll(loadFonts);

  final movies = [for (var i = 1; i <= 4; i++) fakeTitle(i)];

  Future<void> openLibrary(WidgetTester tester) async {
    await tester.tap(find.text('Library'));
    await tester.pumpAndSettle();
  }

  Future<List<String>> saveRating(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('deck-rate')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('star-2')));
    await tester.pumpAndSettle();
    final haptics = recordHaptics(tester);
    await tester.tap(find.byKey(const ValueKey('rating-save')));
    await tester.pumpAndSettle();
    return haptics;
  }

  testWidgets('Get started gives one light impact', (tester) async {
    useSurface(tester);
    final haptics = recordHaptics(tester);
    await tester.pumpWidget(
      testApp(onboarded: false, picks: {'movie': movies}),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('onboarding-start')));
    await tester.pumpAndSettle();
    expect(haptics, ['lightImpact']);
  });

  testWidgets('a successful onboarding save gives one success', (tester) async {
    useSurface(tester);
    await tester.pumpWidget(
      testApp(onboarded: false, picks: {'movie': movies}),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('onboarding-start')));
    await tester.pumpAndSettle();
    final haptics = recordHaptics(tester);
    await tester.tap(find.byKey(const ValueKey('onboarding-skip')));
    await tester.pumpAndSettle();
    expect(haptics, ['successNotification']);
  });

  testWidgets('a rating save gives one success', (tester) async {
    useSurface(tester);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    final haptics = await saveRating(tester);
    expect(haptics, ['successNotification']);
  });

  testWidgets('a failed rating save gives only the error', (tester) async {
    useSurface(tester);
    await tester.pumpWidget(testApp(marks: _FailingRate()));
    await tester.pumpAndSettle();
    final haptics = await saveRating(tester);
    expect(haptics, ['errorNotification']);
  });

  testWidgets('filter Reset gives one selection click', (tester) async {
    useSurface(tester);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    await openLibrary(tester);
    await tester.tap(find.byKey(const ValueKey('library-filter')));
    await tester.pumpAndSettle();
    final haptics = recordHaptics(tester);
    await tester.tap(find.byKey(const ValueKey('filter-reset')));
    await tester.pumpAndSettle();
    expect(haptics, ['selectionClick']);
  });

  testWidgets('confirming Redo gives one medium impact', (tester) async {
    useSurface(tester);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    await openLibrary(tester);
    await tester.tap(find.byKey(const ValueKey('library-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Redo onboarding'));
    await tester.pumpAndSettle();
    final haptics = recordHaptics(tester);
    await tester.tap(find.byKey(const ValueKey('redo-confirm')));
    await tester.pumpAndSettle();
    expect(haptics, ['mediumImpact']);
  });

  testWidgets('a deck button tap gives one selection click', (tester) async {
    useSurface(tester);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    final haptics = recordHaptics(tester);
    await tester.tap(find.byKey(const ValueKey('deck-watched')));
    await tester.pumpAndSettle();
    expect(haptics, ['selectionClick']);
  });

  testWidgets('a committed swipe gives one medium impact', (tester) async {
    useSurface(tester);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    final haptics = recordHaptics(tester);
    final card = find.byWidgetPredicate(
      (w) => w is DeckCard && w.title.id == 1,
    );
    final gesture = await tester.startGesture(tester.getCenter(card));
    for (var i = 0; i < 10; i++) {
      await gesture.moveBy(const Offset(30, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await gesture.up();
    await tester.pumpAndSettle();
    expect(haptics, ['mediumImpact']);
  });

  testWidgets('Discover keeps its card size when the keyboard opens', (
    tester,
  ) async {
    useSurface(tester);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    final card = find.byWidgetPredicate(
      (w) => w is DeckCard && w.title.id == 1,
    );
    final before = tester.getSize(card);
    final nav = tester.getRect(find.byKey(const ValueKey('home-nav')));
    final inset = MediaQuery.paddingOf(
      tester.element(find.byType(Column).first),
    );

    tester.view.viewInsets = const FakeViewPadding(bottom: 900);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();

    expect(tester.getSize(card), before);
    expect(tester.getRect(find.byKey(const ValueKey('home-nav'))), nav);
    expect(
      MediaQuery.paddingOf(tester.element(find.byType(Column).first)),
      inset,
    );
  });

  testWidgets('Library still resizes for the keyboard', (tester) async {
    useSurface(tester);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    await openLibrary(tester);
    final before = tester.getSize(find.byType(IndexedStack)).height;
    tester.view.viewInsets = const FakeViewPadding(bottom: 900);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(IndexedStack)).height, lessThan(before));
  });
}
