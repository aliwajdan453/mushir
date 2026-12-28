import 'dart:async';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:movies_app/core/database/ai_sessions_database.dart';
import 'package:movies_app/core/design_system/components/primary_button.dart';
import 'package:movies_app/core/design_system/foundations/app_space.dart';
import 'package:movies_app/core/device/device_info_provider.dart';
import 'package:movies_app/core/device/network_info_provider.dart';
import 'package:movies_app/core/router/route_paths.dart';
import 'package:movies_app/core/router/routes.dart';
import 'package:movies_app/modules/ask_ai/models/ask_ai_state.dart';
import 'package:movies_app/modules/ask_ai/models/llm_types.dart';
import 'package:movies_app/modules/ask_ai/providers/ai_session_providers.dart';
import 'package:movies_app/modules/ask_ai/providers/llm_runtime_provider.dart';
import 'package:movies_app/modules/ask_ai/repo/ai_session_repository.dart';
import 'package:movies_app/modules/ask_ai/view_models/ask_ai.dart';
import 'package:movies_app/modules/ask_ai/views/ask_ai_page.dart';
import 'package:movies_app/modules/ask_ai/widgets/ask_ai_bottom_bar.dart';
import 'package:movies_app/modules/ask_ai/widgets/ask_ai_setup.dart';
import 'package:movies_app/modules/ask_ai/widgets/model_dialogs.dart';
import 'package:movies_app/shared/titles/providers/title_repository_provider.dart';

import '../../support/fakes.dart';

const _platforms = TargetPlatformVariant({
  TargetPlatform.iOS,
  TargetPlatform.android,
});

const _qwen25 = LlmModelInfo(
  id: 'qwen2.5-1.5b-instruct',
  name: 'Qwen25',
  sizeBytes: 345 * 1000 * 1000,
  file: 'l.bin',
);
const _qwen3 = LlmModelInfo(
  id: 'qwen3-0.6b',
  name: 'Qwen3',
  sizeBytes: 600 * 1000 * 1000,
  file: 'q3.bin',
);
const _gemma = LlmModelInfo(
  id: 'gemma-4-e2b-it',
  name: 'Gemma',
  sizeBytes: 900 * 1000 * 1000,
  file: 'q35.bin',
);

/// The real model ids, so the RAM rules apply.
class _RealRuntime extends FakeLlmRuntime {
  @override
  List<LlmModelInfo> get models => const [_qwen25, _qwen3, _gemma];
}

final _primary = find.byKey(const ValueKey('ask-ai-primary'));
final _footnote = find.byKey(const ValueKey('ask-ai-footnote'));
final _runOn = find.text('Run on');
const _gb6 = 6 << 30;

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  setUpAll(loadFonts);

  late AiSessionsDatabase db;
  late _RealRuntime runtime;
  late FakeDeviceInfo device;
  late FakeNetworkInfo network;

  setUp(() {
    db = AiSessionsDatabase(NativeDatabase.memory());
    runtime = _RealRuntime();
    device = FakeDeviceInfo(ramBytes: _gb6, freeBytes: 50 * 1000 * 1000 * 1000);
    network = FakeNetworkInfo();
  });
  tearDown(() => db.close());

  Widget routed(Widget home) => testApp(
    extra: [
      llmRuntimeProvider.overrideWithValue(runtime),
      deviceInfoProvider.overrideWithValue(device),
      networkInfoProvider.overrideWithValue(network),
      aiSessionRepositoryProvider.overrideWith(
        (ref) async => AiSessionRepository(db),
      ),
      titleRepositoryProvider.overrideWith(
        (ref) async => FakeTitles([fakeTitle(1, watched: true)]),
      ),
      appRouterProvider.overrideWith((ref) {
        final router = GoRouter(
          routes: [
            GoRoute(
              path: AppRoutePaths.home,
              builder: (context, state) => Scaffold(body: home),
            ),
            chatRoute(),
          ],
        );
        ref.onDispose(router.dispose);
        return router;
      }),
    ],
  );

  ProviderContainer containerOf(WidgetTester tester) =>
      ProviderScope.containerOf(tester.element(find.byType(Scaffold).first));

  AskAiState stateOf(WidgetTester tester) =>
      containerOf(tester).read(askAiProvider);

  Future<void> frames(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
  }

  Future<void> openTab(WidgetTester tester) async {
    await tester.pumpWidget(routed(const AskAiPage()));
    await tester.pumpAndSettle();
  }

  Future<void> openChat(WidgetTester tester) async {
    await openTab(tester);
    await tester.tap(_primary);
    await tester.pump();
    await frames(tester);
    await tester.pumpAndSettle();
  }

  Future<void> openSheet(WidgetTester tester, String name) async {
    await tester.tap(find.text(name).first);
    await tester.pumpAndSettle();
  }

  Finder row(String id) => find.byKey(ValueKey('ask-ai-model-$id'));
  Finder delete(String id) => find.byKey(ValueKey('ask-ai-delete-$id'));

  group('rows', () {
    testWidgets('show size, downloaded, recommended and RAM needs', (
      tester,
    ) async {
      useSurface(tester);
      runtime.installedModels = {'qwen3-0.6b'};
      await openTab(tester);
      expect(find.text('345 MB · Recommended'), findsOneWidget);
      expect(find.text('600 MB · Downloaded'), findsOneWidget);
      expect(find.text('900 MB · Needs 8 GB of RAM'), findsOneWidget);
    }, variant: _platforms);

    testWidgets('a small phone recommends the smaller model', (tester) async {
      useSurface(tester);
      device.ramBytes = 4 << 30;
      runtime.installedModels = {'qwen3-0.6b'};
      await openTab(tester);
      expect(find.text('600 MB · Downloaded · Recommended'), findsOneWidget);
      expect(find.text('345 MB · Needs 6 GB of RAM'), findsOneWidget);
    }, variant: _platforms);
  });

  group('delete', () {
    testWidgets('only downloaded rows have it; the chat sheet has none', (
      tester,
    ) async {
      useSurface(tester);
      runtime.installedModels = {'qwen2.5-1.5b-instruct', 'qwen3-0.6b'};
      await openTab(tester);
      expect(delete('qwen2.5-1.5b-instruct'), findsOneWidget);
      expect(delete('qwen3-0.6b'), findsOneWidget);
      expect(delete('gemma-4-e2b-it'), findsNothing);
      await tester.tap(_primary);
      await tester.pump();
      await frames(tester);
      await tester.pumpAndSettle();
      await openSheet(tester, 'Qwen25');
      expect(row('qwen3-0.6b'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('ask-ai-delete-qwen3-0.6b')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('ask-ai-delete-qwen2.5-1.5b-instruct')),
        findsNothing,
      );
    }, variant: _platforms);

    testWidgets('asks, then deletes on confirm and keeps on cancel', (
      tester,
    ) async {
      useSurface(tester);
      runtime.installedModels = {'qwen3-0.6b'};
      await openTab(tester);
      await tester.tap(delete('qwen3-0.6b'));
      await tester.pumpAndSettle();
      expect(find.text('Delete Qwen3?'), findsOneWidget);
      expect(find.text('This frees 600 MB.'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(runtime.uninstalled, isEmpty);
      await tester.tap(delete('qwen3-0.6b'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(runtime.uninstalled, ['qwen3-0.6b']);
      expect(delete('qwen3-0.6b'), findsNothing);
      expect(find.text('600 MB'), findsOneWidget);
    }, variant: _platforms);

    testWidgets('a failure says so in text, with no Retry', (tester) async {
      useSurface(tester);
      runtime
        ..installedModels = {'qwen3-0.6b'}
        ..uninstallError = StateError('x');
      await openTab(tester);
      await tester.tap(delete('qwen3-0.6b'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(find.text('Could not delete that model. Try again.'), findsOne);
      expect(find.byKey(const ValueKey('ask-ai-retry')), findsNothing);
    }, variant: _platforms);

    testWidgets('says when the model is unloaded first', (tester) async {
      useSurface(tester);
      await tester.pumpWidget(
        testApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => confirmDelete(context, _qwen25, loaded: true),
                child: const Text('go'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('go'));
      await tester.pumpAndSettle();
      expect(find.text('This frees 345 MB. It is unloaded first.'), findsOne);
    }, variant: _platforms);
  });

  group('too big', () {
    testWidgets('the tab asks first; cancel keeps the choice', (tester) async {
      useSurface(tester);
      await openTab(tester);
      await tester.tap(row('gemma-4-e2b-it'));
      await tester.pumpAndSettle();
      expect(find.text('Gemma may not run well'), findsOneWidget);
      expect(
        find.text(
          'This model needs 8 GB of RAM. '
          'The app may close or run very slowly.',
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(stateOf(tester).modelId, 'qwen2.5-1.5b-instruct');
      await tester.tap(row('gemma-4-e2b-it'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Use anyway'));
      await tester.pumpAndSettle();
      expect(stateOf(tester).modelId, 'gemma-4-e2b-it');
    }, variant: _platforms);

    testWidgets('a model that fits is chosen without a question', (
      tester,
    ) async {
      useSurface(tester);
      await openTab(tester);
      await tester.tap(row('qwen3-0.6b'));
      await tester.pumpAndSettle();
      expect(stateOf(tester).modelId, 'qwen3-0.6b');
    }, variant: _platforms);

    testWidgets('the chat sheet asks before it loads', (tester) async {
      useSurface(tester);
      await openChat(tester);
      expect(runtime.loadCalls, 1);
      await openSheet(tester, 'Qwen25');
      await tester.tap(row('gemma-4-e2b-it'));
      await tester.pumpAndSettle();
      expect(find.text('Gemma may not run well'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(runtime.loadCalls, 1);
      expect(find.byKey(const ValueKey('model-sheet-close')), findsOneWidget);
      await tester.tap(row('gemma-4-e2b-it'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Use anyway'));
      await tester.pump();
      await frames(tester);
      await tester.pumpAndSettle();
      expect(runtime.loadCalls, 2);
      expect(stateOf(tester).modelId, 'gemma-4-e2b-it');
      expect(find.byKey(const ValueKey('model-sheet-close')), findsNothing);
      expect(tester.takeException(), isNull);
    }, variant: _platforms);
  });

  group('run on', () {
    testWidgets('shows only when the model has both', (tester) async {
      useSurface(tester);
      runtime.backendsByModel = {
        'qwen3-0.6b': const [AskAiBackend.cpu],
      };
      await openTab(tester);
      expect(_runOn, findsOneWidget);
      expect(
        find.text('GPU can be faster. Choose CPU if it fails.'),
        findsOneWidget,
      );
      await tester.tap(row('qwen3-0.6b'));
      await tester.pumpAndSettle();
      expect(_runOn, findsNothing);
      await tester.tap(row('qwen2.5-1.5b-instruct'));
      await tester.pumpAndSettle();
      expect(_runOn, findsOneWidget);
    }, variant: _platforms);

    testWidgets('the chat sheet follows the same rule', (tester) async {
      useSurface(tester);
      await openChat(tester);
      await openSheet(tester, 'Qwen25');
      expect(_runOn, findsOneWidget);
    }, variant: _platforms);

    testWidgets('the chat sheet leaves it out for a CPU-only model', (
      tester,
    ) async {
      useSurface(tester);
      runtime.backendsByModel = {
        'qwen2.5-1.5b-instruct': const [AskAiBackend.cpu],
      };
      await openChat(tester);
      await openSheet(tester, 'Qwen25');
      expect(_runOn, findsNothing);
    }, variant: _platforms);
  });

  group('bottom bar', () {
    testWidgets('a download notes Wi-Fi; a downloaded model does not', (
      tester,
    ) async {
      useSurface(tester);
      runtime.installedModels = {'qwen3-0.6b'};
      await openTab(tester);
      expect(stateOf(tester).modelId, 'qwen3-0.6b');
      expect(find.text('Downloads use Wi-Fi only.'), findsNothing);
      expect(find.text('Load model'), findsOneWidget);
      await tester.tap(row('qwen2.5-1.5b-instruct'));
      await tester.pumpAndSettle();
      expect(find.text('Downloads use Wi-Fi only.'), findsOneWidget);
    }, variant: _platforms);

    testWidgets('no room blocks the download and says why', (tester) async {
      useSurface(tester);
      device.freeBytes = 100 * 1000 * 1000;
      runtime.installedModels = <String>{};
      await openTab(tester);
      expect(find.text('Needs 845 MB free. You have 100 MB.'), findsOneWidget);
      expect(find.text('Downloads use Wi-Fi only.'), findsNothing);
      expect(tester.widget<PrimaryButton>(_primary).onPressed, isNull);
      await containerOf(tester).read(askAiProvider.notifier).initialize();
      await tester.pumpAndSettle();
      expect(stateOf(tester).notice, AskAiNotice.lowStorage);
      expect(find.byKey(const ValueKey('ask-ai-notice-row')), findsNothing);
      expect(runtime.installCalls, isEmpty);
    }, variant: _platforms);

    testWidgets('waiting at 0 percent and with progress', (tester) async {
      useSurface(tester);
      runtime
        ..installedModels = <String>{}
        ..installGate = Completer<void>()
        ..installProgress.add(42);
      final semantics = tester.ensureSemantics();
      await openTab(tester);
      await tester.tap(_primary);
      await tester.pump();
      await tester.pump();
      await frames(tester);
      expect(find.text('Downloading 42%'), findsWidgets);
      final pill = tester.getSize(
        find.byKey(const ValueKey('ask-ai-progress')),
      );
      final fill = tester.getSize(
        find.byKey(const ValueKey('ask-ai-progress-fill')),
      );
      expect(fill.width, closeTo(pill.width * 0.42, 2));
      expect(find.text('Continues when you are back on Wi-Fi.'), findsNothing);
      network.change(false);
      await frames(tester);
      expect(find.text('Waiting for Wi-Fi · 42%'), findsWidgets);
      expect(find.text('Continues when you are back on Wi-Fi.'), findsOne);
      expect(find.byKey(const ValueKey('ask-ai-cancel')), findsOneWidget);
      expect(
        find.bySemanticsLabel('Waiting for Wi-Fi, 42 percent'),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('ask-ai-cancel')));
      await tester.pumpAndSettle();
      semantics.dispose();
    }, variant: _platforms);

    testWidgets('waiting at 0 percent has no number', (tester) async {
      useSurface(tester);
      network.wifi = false;
      runtime.installedModels = <String>{};
      await openTab(tester);
      await tester.tap(_primary);
      await tester.pump();
      await frames(tester);
      expect(find.text('Waiting for Wi-Fi'), findsWidgets);
      expect(find.textContaining('%'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('ask-ai-cancel')));
      await tester.pumpAndSettle();
    }, variant: _platforms);

    testWidgets('the bar keeps one height from idle to waiting', (
      tester,
    ) async {
      useSurface(tester);
      network.wifi = false;
      runtime.installedModels = <String>{};
      await openTab(tester);
      final idle = tester.getTopLeft(_primary).dy;
      await tester.tap(_primary);
      await tester.pump();
      await frames(tester);
      final progress = find.byKey(const ValueKey('ask-ai-progress'));
      expect(tester.getTopLeft(progress).dy, closeTo(idle, 0.5));
      await tester.tap(find.byKey(const ValueKey('ask-ai-cancel')));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(_primary).dy, closeTo(idle, 0.5));
    }, variant: _platforms);
  });

  group('app resume', () {
    testWidgets('refreshes the free space after the first check', (
      tester,
    ) async {
      useSurface(tester);
      await openTab(tester);
      device.freeBytes = 123 * 1000 * 1000;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(stateOf(tester).freeBytes, 123 * 1000 * 1000);
    }, variant: _platforms);

    testWidgets('does nothing before the tab was shown', (tester) async {
      useSurface(tester);
      await tester.pumpWidget(
        routed(
          const Offstage(
            child: Visibility(
              visible: false,
              maintainState: true,
              child: AskAiPage(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(stateOf(tester).freeBytes, isNull);
    }, variant: _platforms);
  });

  group('small screen with large text', () {
    for (final free in [50 * 1000 * 1000 * 1000, 100 * 1000 * 1000]) {
      testWidgets('lays out at 320 wide, free $free', (tester) async {
        useSurface(tester, size: const Size(320, 640), textScale: 2);
        device.freeBytes = free;
        runtime.installedModels = {'qwen3-0.6b'};
        await openTab(tester);
        expect(tester.takeException(), isNull);
        await tester.tap(row('qwen2.5-1.5b-instruct'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.tap(_primary, warnIfMissed: false);
        await tester.pump();
        await frames(tester);
        expect(tester.takeException(), isNull);
      }, variant: _platforms);
    }

    testWidgets('waiting pill fits', (tester) async {
      useSurface(tester, size: const Size(320, 640), textScale: 2);
      network.wifi = false;
      runtime.installedModels = <String>{};
      await openTab(tester);
      await tester.tap(_primary);
      await tester.pump();
      await frames(tester);
      expect(tester.takeException(), isNull);
      expect(_footnote, findsOneWidget);
      final pill = tester.getRect(
        find.byKey(const ValueKey('ask-ai-progress')),
      );
      expect(pill.width, lessThanOrEqualTo(320));
      await tester.tap(find.byKey(const ValueKey('ask-ai-cancel')));
      await tester.pumpAndSettle();
    }, variant: _platforms);
  });

  group('action row', () {
    const sizes = [Size(360, 800), Size(320, 640)];
    final bar = find.byType(AskAiBottomBar);
    final progress = find.byKey(const ValueKey('ask-ai-progress'));
    final cancel = find.byKey(const ValueKey('ask-ai-cancel'));
    final unload = find.byKey(const ValueKey('ask-ai-unload'));

    // Loads while hidden, as a visible ready page opens the chat.
    Future<void> openLoaded(WidgetTester tester) async {
      final visible = ValueNotifier(false);
      addTearDown(visible.dispose);
      await tester.pumpWidget(
        routed(
          ValueListenableBuilder<bool>(
            valueListenable: visible,
            builder: (context, shown, _) => Visibility(
              visible: shown,
              maintainState: true,
              child: const AskAiPage(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await containerOf(tester).read(askAiProvider.notifier).initialize();
      visible.value = true;
      await tester.pumpAndSettle();
    }

    for (final size in sizes) {
      testWidgets('keeps its bottom edge in every state at $size', (
        tester,
      ) async {
        useSurface(tester, size: size);
        runtime
          ..installedModels = <String>{}
          ..installGate = Completer<void>()
          ..installProgress.add(40);
        await openTab(tester);
        final bottom = size.height - AppSpace.s12;
        expect(tester.getRect(bar).bottom, bottom);
        await tester.tap(_primary);
        await tester.pump();
        await tester.pump();
        await frames(tester);
        expect(progress, findsOneWidget);
        expect(tester.getRect(bar).bottom, bottom);
        expect(tester.getRect(cancel).bottom, lessThanOrEqualTo(bottom));
        network.change(false);
        await frames(tester);
        expect(find.text('Waiting for Wi-Fi · 40%'), findsWidgets);
        expect(tester.getRect(bar).bottom, bottom);
        await tester.tap(cancel);
        await tester.pumpAndSettle();
        runtime
          ..installGate = null
          ..installedModels = {'qwen2.5-1.5b-instruct'};
        await tester.pumpWidget(const SizedBox());
        network.change(true);
        await openLoaded(tester);
        expect(unload, findsOneWidget);
        expect(tester.getRect(bar).bottom, bottom);
        expect(tester.getRect(unload).bottom, bottom);
      }, variant: _platforms);

      testWidgets('puts Unload beside Open chat at $size', (tester) async {
        useSurface(tester, size: size);
        runtime.installedModels = {'qwen2.5-1.5b-instruct'};
        await openLoaded(tester);
        final u = tester.getRect(unload);
        final o = tester.getRect(_primary);
        expect(u.top, o.top);
        expect(u.height, o.height);
        expect(o.left - u.right, closeTo(AppSpace.s12, 0.01));
        expect(o.width, greaterThan(u.width));
        expect(u.height, greaterThanOrEqualTo(AppSpace.minTarget));
      }, variant: _platforms);

      testWidgets('scrolls the last line clear of the fade at $size', (
        tester,
      ) async {
        useSurface(tester, size: size);
        runtime.installedModels = {'qwen2.5-1.5b-instruct'};
        await openTab(tester);
        await tester.drag(
          find.byType(CustomScrollView).first,
          const Offset(0, -3000),
        );
        await tester.pumpAndSettle();
        final edge = tester.getRect(bar).top - AppSpace.s8;
        expect(
          tester.getRect(find.byType(AskAiSetup)).bottom,
          lessThanOrEqualTo(edge - AppSpace.s24),
        );
      }, variant: _platforms);
    }

    testWidgets('has no note widget when there is no note', (tester) async {
      useSurface(tester);
      runtime.installedModels = {'qwen2.5-1.5b-instruct'};
      await openTab(tester);
      expect(_footnote, findsNothing);
      await tester.pumpWidget(const SizedBox());
      runtime.installedModels = <String>{};
      await openTab(tester);
      expect(_footnote, findsOneWidget);
    }, variant: _platforms);

    testWidgets('stacks at 2x text on a narrow phone without overflow', (
      tester,
    ) async {
      useSurface(tester, size: const Size(320, 640), textScale: 2);
      runtime
        ..installedModels = <String>{}
        ..installGate = Completer<void>()
        ..installProgress.add(40);
      await openTab(tester);
      await tester.tap(_primary);
      await tester.pump();
      await tester.pump();
      await frames(tester);
      expect(tester.takeException(), isNull);
      expect(
        tester.getRect(progress).bottom,
        lessThan(tester.getRect(cancel).top),
      );
      expect(
        tester.getRect(cancel).height,
        greaterThanOrEqualTo(AppSpace.minTarget),
      );
      await tester.tap(cancel);
      await tester.pumpAndSettle();
      runtime
        ..installGate = null
        ..installedModels = {'qwen2.5-1.5b-instruct'};
      await tester.pumpWidget(const SizedBox());
      await openLoaded(tester);
      expect(tester.takeException(), isNull);
      expect(
        tester.getRect(_primary).bottom,
        lessThan(tester.getRect(unload).top),
      );
      expect(
        tester.getRect(unload).height,
        greaterThanOrEqualTo(AppSpace.minTarget),
      );
    }, variant: _platforms);
  });
}
