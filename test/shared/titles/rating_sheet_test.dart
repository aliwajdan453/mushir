import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:movies_app/core/design_system/foundations/app_theme.dart';
import 'package:movies_app/shared/titles/widgets/rating_sheet.dart';

import '../../support/fakes.dart';

const _variant = TargetPlatformVariant({
  TargetPlatform.iOS,
  TargetPlatform.android,
});

void main() {
  setUpAll(loadFonts);

  Future<void> open(
    WidgetTester tester,
    void Function(RatingResult?) onDone, {
    int? rating,
    String? review,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              key: const ValueKey('open'),
              onPressed: () async => onDone(
                await showRatingSheet(
                  context,
                  title: 'Heat',
                  rating: rating,
                  review: review,
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('open')));
    await tester.pumpAndSettle();
  }

  testWidgets('changing the rating keeps the review field and its text', (
    tester,
  ) async {
    useSurface(tester);
    await open(tester, (_) {});
    await tester.tap(find.byKey(const ValueKey('star-4')));
    await tester.pumpAndSettle();
    final field = find.byKey(const ValueKey('review-field'));
    await tester.tap(field);
    await tester.enterText(field, 'Great');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('star-2')));
    await tester.pumpAndSettle();
    expect(field, findsOneWidget);
    expect(find.text('Great'), findsOneWidget);
    expect(
      tester.widget<EditableText>(find.byType(EditableText)).focusNode.hasFocus,
      isTrue,
    );
  });

  testWidgets('rating without text saves a null review', (tester) async {
    useSurface(tester);
    RatingResult? out;
    var done = false;
    await open(tester, (r) {
      out = r;
      done = true;
    });
    expect(find.byKey(const ValueKey('rating-save')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('star-4')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('rating-save')));
    await tester.pumpAndSettle();
    expect(done, isTrue);
    expect(out, (rating: 4, review: null));
  }, variant: _variant);

  testWidgets('rating with text saves both', (tester) async {
    useSurface(tester);
    RatingResult? out;
    await open(tester, (r) => out = r);
    await tester.tap(find.byKey(const ValueKey('star-2')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('review-field')),
      ' "Dull" 😴 ',
    );
    await tester.tap(find.byKey(const ValueKey('rating-save')));
    await tester.pumpAndSettle();
    expect(out, (rating: 2, review: '"Dull" 😴'));
  }, variant: _variant);

  testWidgets('dismissal returns null', (tester) async {
    useSurface(tester);
    RatingResult? out = (rating: 1, review: null);
    var done = false;
    await open(tester, (r) {
      out = r;
      done = true;
    });
    await tester.tap(find.byKey(const ValueKey('star-5')));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(done, isTrue);
    expect(out, isNull);
  }, variant: _variant);

  testWidgets('prompt follows the rating', (tester) async {
    useSurface(tester);
    await open(tester, (_) {});
    await tester.tap(find.byKey(const ValueKey('star-1')));
    await tester.pumpAndSettle();
    expect(find.text("What didn't you like? (optional)"), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('star-3')));
    await tester.pumpAndSettle();
    expect(find.text('What did you think? (optional)'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('star-5')));
    await tester.pumpAndSettle();
    expect(find.text('What did you like? (optional)'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('star-5')));
    await tester.pumpAndSettle();
    expect(find.text('What did you think? (optional)'), findsNothing);
  }, variant: _variant);

  testWidgets('clearing the text returns a null review', (tester) async {
    useSurface(tester);
    RatingResult? out;
    await open(tester, (r) => out = r, rating: 3, review: 'Fine');
    expect(find.text('Fine'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('review-field')), '');
    await tester.tap(find.byKey(const ValueKey('rating-save')));
    await tester.pumpAndSettle();
    expect(out, (rating: 3, review: null));
  }, variant: _variant);

  testWidgets('clearing the star keeps typed text', (tester) async {
    useSurface(tester);
    RatingResult? out;
    await open(tester, (r) => out = r, rating: 3, review: 'Fine');
    await tester.tap(find.byKey(const ValueKey('star-3')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('rating-save')));
    await tester.pumpAndSettle();
    expect(out, (rating: null, review: 'Fine'));
  }, variant: _variant);

  testWidgets('Save stays above a 300 pt keyboard', (tester) async {
    useSurface(tester);
    tester.view.viewInsets = const FakeViewPadding(bottom: 600);
    addTearDown(tester.view.resetViewInsets);
    await open(tester, (_) {}, rating: 2, review: 'Meh');
    await tester.showKeyboard(find.byKey(const ValueKey('review-field')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('rating-save')));
    await tester.pumpAndSettle();
    final bottom = tester
        .getBottomLeft(find.byKey(const ValueKey('rating-save')))
        .dy;
    expect(bottom, lessThanOrEqualTo(667 - 300));
    expect(tester.takeException(), isNull);
  }, variant: _variant);

  testWidgets('review field is named by the prompt, read once', (tester) async {
    useSurface(tester);
    final handle = tester.ensureSemantics();
    await open(tester, (_) {}, rating: 1);
    final node = tester.getSemantics(
      find.byKey(const ValueKey('review-field')),
    );
    expect(node.label, contains("What didn't you like? (optional)"));
    expect(
      find.bySemanticsLabel(RegExp("What didn't you like")),
      findsOneWidget,
    );
    handle.dispose();
  }, variant: _variant);

  testWidgets('Save is reachable at 2x text with the keyboard open', (
    tester,
  ) async {
    useSurface(tester, textScale: 2);
    tester.view.viewInsets = const FakeViewPadding(bottom: 600);
    addTearDown(tester.view.resetViewInsets);
    RatingResult? out;
    await open(tester, (r) => out = r, rating: 2, review: 'Meh');
    await tester.showKeyboard(find.byKey(const ValueKey('review-field')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('rating-save')));
    await tester.pumpAndSettle();
    expect(
      tester.getBottomLeft(find.byKey(const ValueKey('rating-save'))).dy,
      lessThanOrEqualTo(667 - 300),
    );
    await tester.tap(find.byKey(const ValueKey('rating-save')));
    await tester.pumpAndSettle();
    expect(out, (rating: 2, review: 'Meh'));
    expect(tester.takeException(), isNull);
  }, variant: _variant);
}
