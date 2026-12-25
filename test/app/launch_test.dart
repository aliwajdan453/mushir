import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:movies_app/app/app_gate.dart';
import 'package:movies_app/core/catalog/catalog_install_provider.dart';
import 'package:movies_app/core/catalog/catalog_install_state.dart';
import 'package:movies_app/core/design_system/foundations/app_colors.dart';
import 'package:movies_app/modules/launch/widgets/launch_mark.dart';
import 'package:movies_app/shared/onboarding/view_models/onboarding.dart';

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

  testWidgets('mark keeps one rect across every waiting state', (tester) async {
    useSurface(tester);
    final controller = StreamController<CatalogInstallState>();
    final onboarding = Completer<bool>();
    addTearDown(controller.close);
    await tester.pumpWidget(
      _gate(
        install: controller.stream,
        onboarding: _PendingOnboarding(onboarding),
      ),
    );
    await tester.pump();
    final screen = tester.getRect(find.byType(MaterialApp));
    Rect mark() =>
        tester.getRect(find.byKey(const ValueKey('launch-mark-image')));
    final first = mark();
    expect(first.size, const Size(160, 160));
    expect(first.center, screen.center);

    controller.add(const CatalogInstallState(progress: 0.4, ready: false));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(LaunchMark), findsOneWidget);
    expect(mark(), first);

    controller.add(const CatalogInstallState(progress: 1, ready: true));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(LaunchMark), findsOneWidget);
    expect(mark(), first);
  });

  testWidgets('details appear only after the reveal delay', (tester) async {
    useSurface(tester);
    final controller = StreamController<CatalogInstallState>();
    addTearDown(controller.close);
    await tester.pumpWidget(
      _gate(
        install: controller.stream,
        onboarding: _PendingOnboarding(Completer<bool>()),
      ),
    );
    controller.add(const CatalogInstallState(progress: 0.4, ready: false));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Setting up your library'), findsNothing);
    expect(find.byKey(const ValueKey('install-progress')), findsNothing);

    await tester.pump(const Duration(milliseconds: 150));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Setting up your library'), findsOneWidget);
    final bar = tester.widget<LinearProgressIndicator>(
      find.byKey(const ValueKey('install-progress')),
    );
    expect(bar.value, 0.4);
    final mark = tester.getRect(
      find.byKey(const ValueKey('launch-mark-image')),
    );
    final text = tester.getRect(find.text('Setting up your library'));
    expect(text.top, greaterThanOrEqualTo(mark.bottom + 32));
  });

  testWidgets('details never appear when the catalog is already ready', (
    tester,
  ) async {
    useSurface(tester);
    await tester.pumpWidget(
      _gate(
        install: Stream.value(
          const CatalogInstallState(progress: 1, ready: true),
        ),
        onboarding: _PendingOnboarding(Completer<bool>()),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    expect(find.byType(LaunchMark), findsOneWidget);
    expect(find.text('Setting up your library'), findsNothing);
    expect(find.byKey(const ValueKey('install-progress')), findsNothing);
  });

  testWidgets('canvas ColoredBox sits behind the switcher', (tester) async {
    useSurface(tester);
    await tester.pumpWidget(testApp());
    await tester.pump();
    final box = find.ancestor(
      of: find.byType(AnimatedSwitcher),
      matching: find.byWidgetPredicate(
        (w) => w is ColoredBox && w.color == AppColors.canvas,
      ),
    );
    expect(box, findsWidgets);
  });

  testWidgets('large text on a small surface does not overflow', (
    tester,
  ) async {
    useSurface(tester, size: const Size(320, 568), textScale: 2);
    final controller = StreamController<CatalogInstallState>();
    addTearDown(controller.close);
    await tester.pumpWidget(
      _gate(
        install: controller.stream,
        onboarding: _PendingOnboarding(Completer<bool>()),
      ),
    );
    controller.add(const CatalogInstallState(progress: 0.4, ready: false));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Setting up your library'), findsOneWidget);
    expect(tester.takeException(), isNull);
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

class _PendingOnboarding extends Onboarding {
  _PendingOnboarding(this.completer);

  final Completer<bool> completer;

  @override
  Future<bool> build() => completer.future;
}

Widget _gate({
  required Stream<CatalogInstallState> install,
  required Onboarding onboarding,
}) {
  final overrides = <Override>[
    catalogInstallProvider.overrideWith((ref) => install),
    onboardingProvider.overrideWith(() => onboarding),
  ];
  return ProviderScope(
    overrides: overrides,
    child: const MaterialApp(home: AppGate()),
  );
}
