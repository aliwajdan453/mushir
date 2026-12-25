import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/fakes.dart';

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
}
