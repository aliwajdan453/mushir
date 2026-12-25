import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:movies_app/core/design_system/foundations/app_space.dart';

import '../../support/fakes.dart';

void main() {
  setUpAll(loadFonts);

  const shuttle = ValueKey('poster-hero-shuttle');

  double shuttleRadius(WidgetTester tester) {
    final clip = tester.widget<ClipRRect>(find.byKey(shuttle));
    return (clip.borderRadius as BorderRadius).topLeft.x;
  }

  /// Radius of the flying poster, sampled while the route animates.
  Future<List<double>> sample(WidgetTester tester) async {
    final radii = <double>[];
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 40));
      if (find.byKey(shuttle).evaluate().isNotEmpty) {
        radii.add(shuttleRadius(tester));
      }
    }
    return radii;
  }

  void expectMoves(List<double> radii, {required bool rising}) {
    expect(radii.length, greaterThan(3));
    for (final r in radii) {
      expect(r, inExclusiveRange(AppRadius.poster, AppRadius.deck));
    }
    for (var i = 1; i < radii.length; i++) {
      rising
          ? expect(radii[i], greaterThanOrEqualTo(radii[i - 1]))
          : expect(radii[i], lessThanOrEqualTo(radii[i - 1]));
    }
    expect(radii.first, isNot(radii.last));
  }

  testWidgets('hero radius moves from the card to the detail poster and back', (
    tester,
  ) async {
    useSurface(tester);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('deck-top-movie-1')));
    await tester.pump();
    expectMoves(await sample(tester), rising: false);
    await tester.pumpAndSettle();
    expect(find.byKey(shuttle), findsNothing);

    await tester.tap(find.byKey(const ValueKey('detail-back')));
    await tester.pump();
    expectMoves(await sample(tester), rising: true);
    await tester.pumpAndSettle();
    expect(find.byKey(shuttle), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the deck card keeps its poster while the hero flies', (
    tester,
  ) async {
    useSurface(tester);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('deck-top-movie-1')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    // Card poster (placeholder) plus the flying copy.
    expect(find.byKey(shuttle), findsOneWidget);
    expect(find.text('Title 1'), findsWidgets);
    await tester.pumpAndSettle();
  });

  testWidgets('reduced motion skips the hero', (tester) async {
    useSurface(tester);
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('deck-top-movie-1')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(Hero), findsNothing);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
