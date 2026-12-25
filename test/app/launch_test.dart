import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:movies_app/core/catalog/catalog_install_provider.dart';
import 'package:movies_app/core/catalog/catalog_install_state.dart';
import 'package:movies_app/modules/launch/widgets/launch_mark.dart';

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
    expect(find.text('Welcome to Mushir'), findsOneWidget);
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

  testWidgets('waiting states show a centred LaunchMark that goes away', (
    tester,
  ) async {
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
    await tester.pump();
    expect(find.byType(LaunchMark), findsOneWidget);
    final screen = tester.getRect(find.byType(MaterialApp));
    final mark = tester.getRect(
      find.byKey(const ValueKey('launch-mark-image')),
    );
    expect(mark.size, const Size(160, 160));
    expect(mark.center, screen.center);

    controller.add(const CatalogInstallState(progress: 0.4, ready: false));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(LaunchMark), findsNothing);
    expect(find.text('Setting up your library'), findsWidgets);
  });

  testWidgets('LaunchMark is gone once home shows', (tester) async {
    useSurface(tester);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    expect(find.byType(LaunchMark), findsNothing);
    expect(find.text('Discover'), findsOneWidget);
  });

  testWidgets('LaunchMark is excluded from semantics', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: LaunchMark())),
    );
    expect(
      find.descendant(
        of: find.byType(LaunchMark),
        matching: find.byType(ExcludeSemantics),
      ),
      findsWidgets,
    );
  });
}
