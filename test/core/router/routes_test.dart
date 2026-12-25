import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movies_app/core/router/app_navigator.dart';
import 'package:movies_app/core/router/route_paths.dart';
import 'package:movies_app/core/router/routes.dart';
import 'package:movies_app/shared/titles/navigation/open_title.dart';

import '../../support/fakes.dart';

void main() {
  setUpAll(loadFonts);

  Future<ProviderContainer> start(WidgetTester tester) async {
    useSurface(tester);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    return ProviderScope.containerOf(tester.element(find.byType(Navigator)));
  }

  testWidgets('title route opens without extra', (tester) async {
    final container = await start(tester);
    container.read(appRouterProvider).go(AppRoutePaths.title('movie', 7));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('detail-movie-7')), findsOneWidget);
  });

  testWidgets('invalid id goes home', (tester) async {
    final container = await start(tester);
    container.read(appRouterProvider).go('/title/movie/abc');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('detail-back')), findsNothing);
    expect(find.text('Library'), findsOneWidget);
  });

  testWidgets('invalid type goes home', (tester) async {
    final container = await start(tester);
    container.read(appRouterProvider).go('/title/book/7');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('detail-back')), findsNothing);
    expect(find.text('Library'), findsOneWidget);
  });

  testWidgets('pushing a title then going back returns home', (tester) async {
    final container = await start(tester);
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
    expect(find.text('Library'), findsOneWidget);
  });

  testWidgets('redo dialog cancel closes the dialog and keeps the page', (
    tester,
  ) async {
    await start(tester);
    await tester.tap(find.text('Library'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('library-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Redo onboarding'));
    await tester.pumpAndSettle();
    expect(find.text('Redo onboarding?'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Redo onboarding?'), findsNothing);
    expect(find.byKey(const ValueKey('library-menu')), findsOneWidget);
  });
}
