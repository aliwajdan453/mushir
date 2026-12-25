import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:movies_app/core/catalog/catalog_install_provider.dart';
import 'package:movies_app/core/catalog/catalog_install_state.dart';

import '../support/fakes.dart';

void main() {
  setUpAll(loadFonts);

  testWidgets('install error shows Retry without raw text, retry recovers', (
    tester,
  ) async {
    useSurface(tester);
    var calls = 0;
    await tester.pumpWidget(
      testApp(
        onboarded: false,
        install: catalogInstallProvider.overrideWith((ref) {
          calls++;
          return calls == 1
              ? Stream<CatalogInstallState>.error(StateError('sqlite boom'))
              : Stream.value(
                  const CatalogInstallState(progress: 1, ready: true),
                );
        }),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Retry'), findsOneWidget);
    expect(find.textContaining('boom'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('retry')));
    await tester.pumpAndSettle();
    expect(find.text('Retry'), findsNothing);
    expect(find.text('What have you already watched?'), findsOneWidget);
  });

  testWidgets('install shows determinate progress', (tester) async {
    useSurface(tester);
    final controller = StreamController<CatalogInstallState>();
    addTearDown(controller.close);
    await tester.pumpWidget(
      testApp(
        install: catalogInstallProvider.overrideWith(
          (ref) => controller.stream,
        ),
      ),
    );
    controller.add(const CatalogInstallState(progress: 0.4, ready: false));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Setting up your library'), findsWidgets);
    final bar = tester.widget<LinearProgressIndicator>(
      find.byKey(const ValueKey('install-progress')),
    );
    expect(bar.value, 0.4);
  });

  testWidgets('a ready catalog never flashes the install screen', (
    tester,
  ) async {
    useSurface(tester);
    await tester.pumpWidget(testApp());
    await tester.pump();
    expect(find.text('Setting up your library'), findsNothing);
    await tester.pumpAndSettle();
    expect(find.text('Discover'), findsOneWidget);
  });
}
