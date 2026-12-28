import 'dart:async';

import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:movies_app/core/database/ai_sessions_database.dart';
import 'package:movies_app/core/design_system/foundations/app_colors.dart';
import 'package:movies_app/core/device/device_info_provider.dart';
import 'package:movies_app/core/device/network_info_provider.dart';
import 'package:movies_app/core/router/route_paths.dart';
import 'package:movies_app/core/router/routes.dart';
import 'package:movies_app/modules/ask_ai/models/ask_ai_state.dart';
import 'package:movies_app/modules/ask_ai/models/llm_types.dart';
import 'package:movies_app/modules/ask_ai/models/session_stats.dart';
import 'package:movies_app/modules/ask_ai/providers/ai_session_providers.dart';
import 'package:movies_app/modules/ask_ai/providers/llm_runtime_provider.dart';
import 'package:movies_app/modules/ask_ai/repo/ai_session_repository.dart';
import 'package:movies_app/modules/ask_ai/repo/ask_ai_tools.dart';
import 'package:movies_app/modules/ask_ai/view_models/ask_ai.dart';
import 'package:movies_app/modules/ask_ai/views/ask_ai_page.dart';
import 'package:movies_app/modules/ask_ai/views/session_detail_page.dart';
import 'package:movies_app/modules/ask_ai/views/session_info_page.dart';
import 'package:movies_app/modules/ask_ai/views/sessions_page.dart';
import 'package:movies_app/modules/ask_ai/widgets/chat_title_tile.dart';
import 'package:movies_app/modules/ask_ai/widgets/message_bubble.dart';
import 'package:movies_app/modules/ask_ai/widgets/thinking_indicator.dart';
import 'package:movies_app/shared/titles/models/title_view.dart';
import 'package:movies_app/shared/titles/providers/title_repository_provider.dart';
import 'package:movies_app/shared/titles/view_models/marks.dart';

import '../../support/fakes.dart';

const _platforms = TargetPlatformVariant({
  TargetPlatform.iOS,
  TargetPlatform.android,
});

final _primary = find.byKey(const ValueKey('ask-ai-primary'));
const _primaryKey = ValueKey('ask-ai-primary');
final _unload = find.byKey(const ValueKey('ask-ai-unload'));
final _field = find.descendant(
  of: find.byKey(const ValueKey('chat-field')),
  matching: find.byType(EditableText),
);
final _send = find.byKey(const ValueKey('chat-send'));

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  setUpAll(loadFonts);

  late AiSessionsDatabase db;
  late FakeLlmRuntime runtime;
  late FakeTitles titles;

  setUp(() {
    db = AiSessionsDatabase(NativeDatabase.memory());
    runtime = FakeLlmRuntime();
    titles = FakeTitles([fakeTitle(1, watched: true)]);
  });
  tearDown(() => db.close());

  List<Override> extra() => [
    llmRuntimeProvider.overrideWithValue(runtime),
    deviceInfoProvider.overrideWithValue(FakeDeviceInfo()),
    networkInfoProvider.overrideWithValue(FakeNetworkInfo()),
    aiSessionRepositoryProvider.overrideWith(
      (ref) async => AiSessionRepository(db),
    ),
    titleRepositoryProvider.overrideWith((ref) async => titles),
  ];

  Widget app(Widget home) => testApp(
    home: Scaffold(body: home),
    extra: extra(),
  );

  Widget routed(Widget home) => testApp(
    extra: [
      ...extra(),
      appRouterProvider.overrideWith((ref) {
        final router = GoRouter(
          routes: [
            GoRoute(
              path: AppRoutePaths.home,
              builder: (context, state) => Scaffold(body: home),
            ),
            chatRoute(),
            sessionRoute(),
            sessionInfoRoute(),
            GoRoute(
              path: AppRoutePaths.askAiSessions,
              builder: (context, state) => const SessionsPage(),
            ),
          ],
        );
        ref.onDispose(router.dispose);
        return router;
      }),
    ],
  );

  ProviderContainer containerOf(WidgetTester tester) =>
      ProviderScope.containerOf(tester.element(find.byType(Scaffold).first));

  // Frames only; the thinking and loading indicators never settle.
  Future<void> frames(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
  }

  Future<void> openChat(WidgetTester tester) async {
    await tester.pumpWidget(routed(const AskAiPage()));
    await tester.pumpAndSettle();
    await tester.tap(_primary);
    await tester.pump();
    await frames(tester);
    await tester.pumpAndSettle();
    expect(_field, findsOneWidget);
  }

  Future<void> say(WidgetTester tester, String text) async {
    await tester.enterText(_field, text);
    await tester.pump();
    await tester.tap(_send);
    await tester.pump();
    await tester.pump();
  }

  FakeLlmSession session() => runtime.sessions.single;

  Future<void> finishReply(WidgetTester tester, String text) async {
    session().reply!.add(text);
    await tester.pump();
    await session().reply!.close();
    await tester.pumpAndSettle();
  }

  String allText(WidgetTester tester) => tester
      .widgetList<RichText>(find.byType(RichText))
      .map((w) => w.text.toPlainText())
      .join('\n');

  group('setup', () {
    testWidgets('lists the models, one action, no stats or type switch', (
      tester,
    ) async {
      useSurface(tester);
      runtime.installed = false;
      await tester.pumpWidget(routed(const AskAiPage()));
      await tester.pumpAndSettle();
      expect(find.text('Ask AI'), findsWidgets);
      expect(find.text('Alpha'), findsOneWidget);
      expect(find.text('Beta'), findsOneWidget);
      expect(find.text('Run on'), findsOneWidget);
      expect(find.textContaining('GPU can be faster'), findsOneWidget);
      expect(find.text('Download and load · 315 MB'), findsOneWidget);
      expect(find.text('Movies'), findsNothing);
      expect(find.text('Shows'), findsNothing);
      expect(find.textContaining('tokens'), findsNothing);
      expect(find.textContaining('In memory'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('ask-ai-model-b')));
      await tester.pumpAndSettle();
      expect(containerOf(tester).read(askAiProvider).modelId, 'b');
      runtime.installed = true;
    }, variant: _platforms);

    testWidgets('the action fills the page width and the bar keeps its size', (
      tester,
    ) async {
      useSurface(tester);
      runtime.loadGate = Completer<void>();
      await tester.pumpWidget(routed(const AskAiPage()));
      await tester.pumpAndSettle();
      final width =
          tester.view.physicalSize.width / tester.view.devicePixelRatio;
      final button = tester.getSize(find.byKey(_primaryKey));
      expect(button.width, width - 40);
      await tester.tap(_primary);
      await tester.pump();
      await frames(tester);
      final bar = tester.getSize(find.byKey(const ValueKey('ask-ai-progress')));
      final cancel = tester.getRect(
        find.byKey(const ValueKey('ask-ai-cancel')),
      );
      expect(bar.height, button.height);
      final pill = tester.getRect(
        find.byKey(const ValueKey('ask-ai-progress')),
      );
      expect(cancel.left - pill.right, 12);
      expect(cancel.right, button.width + 20);
      final label = tester.getRect(find.text('Loading Alpha'));
      final box = tester.getRect(find.byKey(const ValueKey('ask-ai-progress')));
      expect(label.center.dx, closeTo(box.center.dx, 2));
      runtime.loadGate!.complete();
      await tester.pumpAndSettle();
    }, variant: _platforms);

    testWidgets('a downloaded model says Load model', (tester) async {
      useSurface(tester);
      await tester.pumpWidget(routed(const AskAiPage()));
      await tester.pumpAndSettle();
      expect(find.text('Load model'), findsOneWidget);
      expect(find.textContaining('Downloaded'), findsWidgets);
    }, variant: _platforms);

    testWidgets('download fills, cancels, then loads and opens a chat', (
      tester,
    ) async {
      useSurface(tester);
      runtime
        ..installed = false
        ..installProgress.add(40)
        ..installGate = Completer<void>();
      await tester.pumpWidget(routed(const AskAiPage()));
      await tester.pumpAndSettle();
      await tester.tap(_primary);
      await tester.pump();
      await tester.pump();
      await frames(tester);
      expect(find.text('Downloading 40%'), findsWidgets);
      final cancel = find.byKey(const ValueKey('ask-ai-cancel'));
      expect(cancel, findsOneWidget);
      await tester.tap(cancel);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('ask-ai-cancel')), findsNothing);
      expect(find.textContaining('Download and load'), findsOneWidget);
      runtime
        ..installGate = null
        ..installProgress.clear();
      await tester.tap(_primary);
      await tester.pump();
      await frames(tester);
      await tester.pumpAndSettle();
      expect(_field, findsOneWidget);
    }, variant: _platforms);

    testWidgets('no chat opens while the tab is hidden', (tester) async {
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
      final container = containerOf(tester);
      await container.read(askAiProvider.notifier).initialize();
      await tester.pumpAndSettle();
      expect(container.read(askAiProvider).phase, AskAiPhase.ready);
      expect(_field, findsNothing);
    }, variant: _platforms);

    testWidgets('no chat opens under another page', (tester) async {
      useSurface(tester);
      await tester.pumpWidget(routed(const AskAiPage()));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('ask-ai-sessions')));
      await tester.pumpAndSettle();
      final container = containerOf(tester);
      await container.read(askAiProvider.notifier).initialize();
      await tester.pumpAndSettle();
      expect(container.read(askAiProvider).phase, AskAiPhase.ready);
      expect(_field, findsNothing);
      expect(find.text('Sessions'), findsWidgets);
    }, variant: _platforms);

    testWidgets('the ready card offers Open chat and Unload', (tester) async {
      useSurface(tester);
      runtime
        ..loadedBackend = AskAiBackend.cpu
        ..memory = 900 * 1000 * 1000;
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
      expect(_field, findsNothing);
      expect(find.textContaining('GPU was not available'), findsOneWidget);
      expect(find.text('Using 900 MB'), findsOneWidget);
      expect(find.text('Open chat'), findsOneWidget);
      await tester.tap(_primary);
      await tester.pumpAndSettle();
      expect(_field, findsOneWidget);
      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await tester.pumpAndSettle();
      await tester.tap(_unload);
      await tester.pumpAndSettle();
      expect(find.text('Load model'), findsOneWidget);
      expect(runtime.sessions.single.closed, isTrue);
    }, variant: _platforms);

    testWidgets('a failure reads as one line with Retry', (tester) async {
      useSurface(tester);
      runtime.loadError = const LlmLoadFailed('x');
      await tester.pumpWidget(routed(const AskAiPage()));
      await tester.pumpAndSettle();
      await tester.tap(_primary);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('ask-ai-notice')), findsOneWidget);
      runtime.loadError = null;
      await tester.tap(find.byKey(const ValueKey('ask-ai-retry')));
      await tester.pump();
      await frames(tester);
      await tester.pumpAndSettle();
      expect(_field, findsOneWidget);
    }, variant: _platforms);

    for (final size in [const Size(402, 874), const Size(375, 667)]) {
      testWidgets('controls fit and stay clear of the bar at $size', (
        tester,
      ) async {
        useSurface(tester, size: size);
        await tester.pumpWidget(testApp(extra: extra()));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Ask AI'));
        await tester.pumpAndSettle();
        final nav = tester.getRect(find.byKey(const ValueKey('home-nav')));
        final primary = tester.getRect(_primary);
        final control = find.byKey(const ValueKey('ask-ai-backend-GPU')).first;
        await tester.ensureVisible(control);
        await tester.pumpAndSettle();
        final backend = tester.getRect(control);
        expect(primary.overlaps(nav), isFalse);
        expect(primary.bottom, lessThanOrEqualTo(nav.top + 1));
        expect(backend.bottom, lessThanOrEqualTo(primary.top));
        expect(find.byKey(const ValueKey('ask-ai-type-Movies')), findsNothing);
      }, variant: _platforms);
    }

    testWidgets('large text lays out', (tester) async {
      useSurface(tester, textScale: 2);
      await tester.pumpWidget(routed(const AskAiPage()));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(
        find.text('Run on'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Run on'), findsOneWidget);
    }, variant: _platforms);

    testWidgets('reduced motion still works', (tester) async {
      useSurface(tester);
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: routed(const AskAiPage()),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final semantics = tester.ensureSemantics();
      await tester.pump();
      expect(find.bySemanticsLabel(RegExp('Past chats')), findsOneWidget);
      semantics.dispose();
    }, variant: _platforms);
  });

  group('chat', () {
    testWidgets('starts empty with starter chips that send as messages', (
      tester,
    ) async {
      useSurface(tester);
      await openChat(tester);
      for (final text in [
        'Suggest 5 movies',
        'Suggest 5 shows',
        'What should I watch tonight?',
      ]) {
        expect(find.text(text), findsOneWidget);
      }
      session().scripts.add([
        const FakeCall(searchToolName),
        const FakeText('1. **Severance** - tense'),
      ]);
      await tester.tap(find.text('Suggest 5 shows'));
      await tester.pumpAndSettle();
      expect(find.text('Suggest 5 shows'), findsOneWidget);
      expect(find.text('Suggest 5 movies'), findsNothing);
      expect(session().prompts.single, 'Suggest 5 shows');
      expect(find.text('Suggest 5 movies'), findsNothing);
      final turn = (await AiSessionRepository(
        db,
      ).sessions()).single.turns.single;
      expect(turn.request, 'Suggest 5 shows');
      expect(turn.mediaType, 'tv');
    }, variant: _platforms);

    testWidgets('a line becomes a tile once it is complete', (tester) async {
      useSurface(tester);
      titles = FakeTitles(
        [fakeTitle(1, watched: true)],
        catalog: {'Heat': fakeTitle(7, name: 'Heat')},
      );
      await openChat(tester);
      await say(tester, 'hello there');
      session().reply!.add('- **Heat** (2021) - cold');
      await tester.pump();
      await tester.pump();
      expect(find.byType(ChatTitleTile), findsNothing);
      expect(titles.matchCalls, 0);
      session().reply!.add(' and sharp\n- **Alien** (1979');
      await tester.pump();
      await tester.pump();
      await tester.pump();
      expect(find.byType(ChatTitleTile), findsOneWidget);
      expect(find.text('cold and sharp'), findsOneWidget);
      expect(titles.matchCalls, 1);
      session().reply!.add(') - dread');
      await tester.pump();
      await tester.pump();
      expect(titles.matchCalls, 1);
      await session().reply!.close();
      await tester.pumpAndSettle();
      expect(find.byType(ChatTitleTile), findsOneWidget);
      expect(find.text('Not in your library'), findsOneWidget);
    }, variant: _platforms);

    testWidgets('the thinking bubble hugs its text', (tester) async {
      useSurface(tester);
      await openChat(tester);
      await say(tester, 'hello there');
      final bubble = find.ancestor(
        of: find.byType(ThinkingIndicator),
        matching: find.byType(MessageBubble),
      );
      expect(bubble, findsOneWidget);
      final box = find.descendant(
        of: bubble,
        matching: find.byType(DecoratedBox),
      );
      expect(tester.getSize(box.first).width, lessThan(160));
      await finishReply(tester, 'ok');
    }, variant: _platforms);

    testWidgets('a tile follows watched marks without a restart', (
      tester,
    ) async {
      useSurface(tester);
      titles = FakeTitles(
        [fakeTitle(1, watched: true)],
        catalog: {'Heat': fakeTitle(7, name: 'Heat')},
      );
      await openChat(tester);
      await say(tester, 'hello there');
      await finishReply(tester, '- **Heat** (2021) - cold');
      expect(find.text('Watched'), findsNothing);
      containerOf(tester)
          .read(marksProvider.notifier)
          .publish(const [TitleMark(id: 7, type: 'movie', watched: true)]);
      await tester.pump();
      expect(find.text('Watched'), findsOneWidget);
    }, variant: _platforms);

    testWidgets('tiles fill the width and survive large text', (tester) async {
      useSurface(tester, size: const Size(320, 640));
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      titles = FakeTitles(
        [fakeTitle(1, watched: true)],
        catalog: {'Heat': fakeTitle(7, name: 'Heat')},
      );
      await openChat(tester);
      await say(tester, 'hello there');
      await finishReply(
        tester,
        '- **Heat** (2021) - a very long reason that keeps going and going '
        'for far more than three lines on a small screen at large text sizes',
      );
      expect(tester.takeException(), isNull);
      final tile = find.byType(ChatTitleTile);
      expect(tile, findsOneWidget);
      expect(tester.getSize(tile).width, 320 - 40);
      expect(tester.getSize(tile).height, greaterThanOrEqualTo(44));
    }, variant: _platforms);

    testWidgets('blank text cannot be sent', (tester) async {
      useSurface(tester);
      await openChat(tester);
      await tester.enterText(_field, '   ');
      await tester.pump();
      await tester.tap(_send);
      await tester.pump();
      expect(session().prompts, isEmpty);
      expect(containerOf(tester).read(askAiProvider).messages, isEmpty);
    }, variant: _platforms);

    testWidgets('thinking shows until the first token, then the reply', (
      tester,
    ) async {
      useSurface(tester);
      await openChat(tester);
      await say(tester, 'hello there');
      expect(find.text('Thinking'), findsOneWidget);
      expect(find.text('hello there'), findsOneWidget);
      session().reply!.add('Try **Heat**');
      await tester.pump();
      await frames(tester);
      expect(find.text('Thinking'), findsNothing);
      expect(allText(tester), contains('Try Heat'));
      expect(allText(tester), isNot(contains('**')));
      await session().reply!.close();
      await tester.pumpAndSettle();
      expect(allText(tester), contains('Try Heat'));
    }, variant: _platforms);

    testWidgets('half-written marks never show while streaming', (
      tester,
    ) async {
      useSurface(tester);
      await openChat(tester);
      await say(tester, 'hello');
      session().reply!.add('Try **He');
      await tester.pump();
      await frames(tester);
      expect(allText(tester), isNot(contains('*')));
      await finishReply(tester, 'at**');
      expect(allText(tester), contains('Try Heat'));
    }, variant: _platforms);

    testWidgets('send becomes stop, and the chat is usable after', (
      tester,
    ) async {
      useSurface(tester);
      await openChat(tester);
      await say(tester, 'one');
      final semantics = tester.ensureSemantics();
      expect(find.bySemanticsLabel('Stop'), findsOneWidget);
      session().reply!.add('Par');
      await tester.pump();
      await tester.tap(_send);
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Send'), findsOneWidget);
      expect(find.text('Stopped'), findsOneWidget);
      expect(allText(tester), contains('Par'));
      await say(tester, 'two');
      await finishReply(tester, 'Fine');
      expect(session().prompts, hasLength(2));
      expect(session().instructions, hasLength(1));
      semantics.dispose();
    }, variant: _platforms);

    testWidgets('a failed reply shows a note and Retry sends it again', (
      tester,
    ) async {
      useSurface(tester);
      await openChat(tester);
      session().failWith = const LlmGenerationFailed('boom');
      await say(tester, 'one');
      await tester.pumpAndSettle();
      expect(find.text('The reply failed.'), findsOneWidget);
      session().failWith = null;
      await tester.tap(find.byKey(const ValueKey('chat-retry')));
      await tester.pump();
      await tester.pump();
      await finishReply(tester, 'Fine');
      expect(find.text('The reply failed.'), findsNothing);
      expect(find.text('one'), findsOneWidget);
    }, variant: _platforms);

    testWidgets('a full chat says so and New chat starts over', (tester) async {
      useSurface(tester);
      await openChat(tester);
      session().failWith = const LlmContextLimit();
      await say(tester, 'one');
      await tester.pumpAndSettle();
      expect(find.text('This chat is full'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('chat-full-new')));
      await tester.pumpAndSettle();
      expect(find.text('This chat is full'), findsNothing);
      expect(find.text('Suggest 5 movies'), findsOneWidget);
    }, variant: _platforms);

    testWidgets('the menu starts a new chat and unloads', (tester) async {
      useSurface(tester);
      await openChat(tester);
      await say(tester, 'one');
      await finishReply(tester, 'Fine');
      Future<void> menu(String item) async {
        await tester.tap(find.byKey(const ValueKey('chat-menu')));
        await tester.pumpAndSettle();
        await tester.tap(find.text(item).last);
        await tester.pumpAndSettle();
      }

      await menu('New chat');
      expect(find.text('one'), findsNothing);
      expect(find.text('Suggest 5 movies'), findsOneWidget);
      await say(tester, 'two');
      await finishReply(tester, 'Fine');
      await menu('Unload model');
      expect(find.text('two'), findsOneWidget);
      expect(
        find.text('The model was unloaded to free memory'),
        findsOneWidget,
      );
      expect(_field, findsNothing);
      await tester.tap(find.text('Load and start a new chat'));
      await tester.pump();
      await frames(tester);
      await tester.pumpAndSettle();
      expect(_field, findsOneWidget);
      expect(find.text('two'), findsNothing);
    }, variant: _platforms);

    testWidgets('going to the background unloads and keeps the messages', (
      tester,
    ) async {
      useSurface(tester);
      await openChat(tester);
      await say(tester, 'one');
      await finishReply(tester, 'Fine');
      [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ].forEach(tester.binding.handleAppLifecycleStateChanged);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      [
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ].forEach(tester.binding.handleAppLifecycleStateChanged);
      await tester.pumpAndSettle();
      expect(find.text('one'), findsOneWidget);
      expect(
        find.text('The model was unloaded to free memory'),
        findsOneWidget,
      );
      expect(runtime.sessions.single.closed, isTrue);
    }, variant: _platforms);

    testWidgets('the bar shows the model and the speed line appears', (
      tester,
    ) async {
      useSurface(tester);
      await openChat(tester);
      final semantics = tester.ensureSemantics();
      expect(find.bySemanticsLabel('Model, Alpha, change'), findsOneWidget);
      semantics.dispose();
      final rateBefore = tester.getRect(
        find.byKey(const ValueKey('chat-rate')),
      );
      await say(tester, 'one');
      await finishReply(tester, 'Fine');
      expect(
        tester.getRect(find.byKey(const ValueKey('chat-rate'))),
        rateBefore,
      );
      expect(find.textContaining('tokens/s'), findsOneWidget);
      expect(find.textContaining('tokens/s').evaluate(), isNotEmpty);
    }, variant: _platforms);

    testWidgets('a long model name fits the bar at text scale 2', (
      tester,
    ) async {
      useSurface(tester, textScale: 2);
      await tester.pumpWidget(routed(const AskAiPage()));
      await tester.pumpAndSettle();
      final container = containerOf(tester);
      await container.read(askAiProvider.notifier).selectModel('c');
      await tester.tap(_primary);
      await tester.pump();
      await frames(tester);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final title = find.byKey(const ValueKey('chat-field'));
      expect(title, findsOneWidget);
      expect(find.textContaining('Gemma 4'), findsWidgets);
    }, variant: _platforms);

    testWidgets('the model sheet switches in a new chat', (tester) async {
      useSurface(tester);
      await openChat(tester);
      await say(tester, 'one');
      await finishReply(tester, 'Fine');
      await tester.tap(find.text('Alpha'));
      await tester.pumpAndSettle();
      expect(find.text('Switching starts a new chat.'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('ask-ai-model-a')));
      await tester.pumpAndSettle();
      expect(find.text('Switching starts a new chat.'), findsNothing);
      expect(runtime.loadCalls, 1);
      await tester.tap(find.text('Alpha'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('ask-ai-model-b')));
      await tester.pump();
      await frames(tester);
      await tester.pumpAndSettle();
      expect(runtime.loadCalls, 2);
      expect(find.text('Beta'), findsWidgets);
      expect(find.text('one'), findsNothing);
      expect(find.text('Suggest 5 movies'), findsOneWidget);
    }, variant: _platforms);

    testWidgets('a failed switch keeps the messages and offers Alpha', (
      tester,
    ) async {
      useSurface(tester);
      await openChat(tester);
      await say(tester, 'one');
      await finishReply(tester, 'Fine');
      runtime.loadError = const LlmLoadFailed('x');
      await tester.tap(find.text('Alpha'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('ask-ai-model-b')));
      await tester.pumpAndSettle();
      expect(find.text('one'), findsOneWidget);
      expect(find.textContaining('could not be loaded'), findsOneWidget);
      runtime.loadError = null;
      await tester.tap(find.text('Load Alpha'));
      await tester.pump();
      await frames(tester);
      await tester.pumpAndSettle();
      expect(_field, findsOneWidget);
      expect(find.text('one'), findsNothing);
    }, variant: _platforms);

    testWidgets('the menu opens the session info', (tester) async {
      useSurface(tester, size: const Size(375, 1400));
      await openChat(tester);
      await say(tester, 'one');
      await finishReply(tester, 'Fine');
      await tester.tap(find.byKey(const ValueKey('chat-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Session info'));
      await tester.pumpAndSettle();
      expect(find.text('Session info'), findsWidgets);
      expect(find.text('Show prompt'), findsOneWidget);
    }, variant: _platforms);

    testWidgets('the composer follows the keyboard', (tester) async {
      useSurface(tester);
      await openChat(tester);
      tester.view.viewInsets = const FakeViewPadding(bottom: 600);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
      final composer = tester.getRect(find.byKey(const ValueKey('chat-field')));
      expect(composer.bottom, lessThanOrEqualTo(667 - 300 + 1));
      expect(tester.takeException(), isNull);
    }, variant: _platforms);

    testWidgets('a long reply scrolls and offers Jump to latest', (
      tester,
    ) async {
      useSurface(tester);
      await openChat(tester);
      await say(tester, 'one');
      await finishReply(
        tester,
        List.filled(40, 'A line of text.').join('\n\n'),
      );
      await tester.drag(find.byType(ListView).first, const Offset(0, 600));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('chat-jump')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('chat-jump')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('chat-jump')), findsNothing);
    }, variant: _platforms);

    testWidgets('large text lays out a conversation', (tester) async {
      useSurface(tester, textScale: 2);
      await openChat(tester);
      await say(tester, 'one');
      await finishReply(
        tester,
        '- Spider-Man: No Way Home (2021) - a long reason',
      );
      expect(tester.takeException(), isNull);
    }, variant: _platforms);
  });

  testWidgets('session screens paint on the canvas colour', (tester) async {
    useSurface(tester);
    await tester.pumpWidget(app(const SessionsPage()));
    await tester.pumpAndSettle();
    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).last);
    expect(scaffold.backgroundColor, AppColors.canvas);
  }, variant: _platforms);

  testWidgets('sessions list shows newest first and an empty state', (
    tester,
  ) async {
    useSurface(tester);
    await tester.pumpWidget(app(const SessionsPage()));
    await tester.pumpAndSettle();
    expect(find.text('No sessions yet'), findsOneWidget);

    final repo = AiSessionRepository(db);
    final id = await repo.startSession(_session(DateTime(2026, 5, 2)));
    await repo.startSession(_session(DateTime(2026, 6, 2), model: 'b'));
    await repo.startTurn(_turn(id));
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(app(const SessionsPage()));
    await tester.pumpAndSettle();
    expect(find.text('Beta'), findsOneWidget);
    expect(find.text('Alpha'), findsOneWidget);
    expect(find.textContaining('1 reply'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Beta')).dy,
      lessThan(tester.getTopLeft(find.text('Alpha')).dy),
    );
  }, variant: _platforms);

  testWidgets('session info hides missing values and shows stats once', (
    tester,
  ) async {
    useSurface(tester, size: const Size(375, 1400));
    final repo = AiSessionRepository(db);
    final id = await repo.startSession(_session(DateTime(2026, 5, 2)));
    final turn = await repo.startTurn(_turn(id));
    await repo.updateTurn(turn, _finished());
    await tester.pumpWidget(app(SessionInfoPage(id: id)));
    await tester.pumpAndSettle();
    expect(find.text('Session info'), findsWidgets);
    expect(find.text('Memory'), findsOneWidget);
    expect(find.text('Average speed'), findsOneWidget);
    expect(find.text('Best speed'), findsOneWidget);
    expect(find.text('Download'), findsNothing);
    expect(find.text('Problem'), findsNothing);
    expect(find.text('After unload'), findsNothing);
    expect(find.text('Show prompt'), findsOneWidget);
    expect(find.text('the prompt text'), findsNothing);
    await tester.tap(find.text('Show prompt'));
    await tester.pump();
    expect(find.text('the prompt text'), findsOneWidget);
    expect(find.text('Titles used'), findsOneWidget);
    expect(find.textContaining('First token'), findsOneWidget);
    expect(find.textContaining('tokens/s'), findsWidgets);
    expect(find.textContaining('21 tokens'), findsOneWidget);
    expect(find.textContaining('100 in'), findsOneWidget);
  }, variant: _platforms);

  group('chat', () {
    Widget chatApp(int id, {Widget? home}) => testApp(
      extra: [
        ...extra(),
        appRouterProvider.overrideWith((ref) {
          final router = GoRouter(
            routes: [
              GoRoute(
                path: AppRoutePaths.home,
                builder: (context, state) => home ?? SessionDetailPage(id: id),
              ),
              sessionInfoRoute(),
            ],
          );
          ref.onDispose(router.dispose);
          return router;
        }),
      ],
    );

    final info = find.byKey(const ValueKey('session-info'));

    testWidgets('shows both sides and none of the stats', (tester) async {
      useSurface(tester);
      final repo = AiSessionRepository(db);
      final id = await repo.startSession(_session(DateTime(2026, 5, 2)));
      final turn = await repo.startTurn(_turn(id));
      await repo.updateTurn(
        turn,
        const AiTurnsCompanion(
          status: Value(TurnStatus.complete),
          reply: Value('- Heat (1995) - cold\nplain line'),
          outputTokens: Value(21),
          inputTokens: Value(100),
          ttftMs: Value(1000),
          durationMs: Value(3000),
        ),
      );
      await tester.pumpWidget(chatApp(id));
      await tester.pumpAndSettle();
      final request = find.text('Suggest 5 movies');
      expect(request, findsOneWidget);
      final reply = find.textContaining('Heat (1995)', findRichText: true);
      expect(reply, findsOneWidget);
      expect(allText(tester), contains('plain line'));
      expect(
        tester.getTopLeft(request).dx,
        greaterThan(tester.getTopLeft(reply).dx),
      );
      expect(find.text('2026-05-01 12:00'), findsOneWidget);
      for (final stat in ['tokens', 'First token', 'Memory', 'Context']) {
        expect(find.textContaining(stat), findsNothing, reason: stat);
      }
      final semantics = tester.ensureSemantics();
      expect(find.bySemanticsLabel(RegExp('You asked')), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('Model replied')), findsOneWidget);
      semantics.dispose();
    }, variant: _platforms);

    testWidgets('catalog titles in a saved reply become tiles', (tester) async {
      useSurface(tester);
      titles = FakeTitles(
        [fakeTitle(1, watched: true)],
        catalog: {'Heat': fakeTitle(7, name: 'Heat', watched: true)},
        suggestions: [fakeTitle(9, name: 'The Grinch')],
      );
      final repo = AiSessionRepository(db);
      final id = await repo.startSession(_session(DateTime(2026, 5, 2)));
      final turn = await repo.startTurn(
        _turn(id).copyWith(
          contextTitles: const Value(
            '[{"id":9,"type":"movie","title":"The Grinch","year":2021,'
            ' "candidate":true}]',
          ),
        ),
      );
      await repo.updateTurn(
        turn,
        const AiTurnsCompanion(
          status: Value(TurnStatus.complete),
          reply: Value(
            'Try these:\n- **Heat** (2021) - cold and precise\n'
            '- **How The Grinch** (2021) - green\n'
            '- **Ghost Film** (1999) - nothing\n'
            '- **Heat** (2021) - again\nEnjoy!',
          ),
        ),
      );
      await tester.pumpWidget(chatApp(id));
      await tester.pumpAndSettle();
      expect(find.byType(ChatTitleTile), findsNWidgets(2));
      expect(find.text('Heat'), findsWidgets);
      expect(find.text('The Grinch'), findsWidgets);
      expect(find.text('cold and precise'), findsOneWidget);
      expect(find.text('Watched'), findsOneWidget);
      expect(find.text('Not in your library'), findsOneWidget);
      expect(allText(tester), contains('Ghost Film'));
      expect(allText(tester), contains('Try these:'));
      expect(allText(tester), contains('Enjoy!'));
      final semantics = tester.ensureSemantics();
      expect(
        find.bySemanticsLabel(
          RegExp(r'Heat, 2021, score 8\.1, watched, cold and precise'),
        ),
        findsOneWidget,
      );
      semantics.dispose();
    }, variant: _platforms);

    testWidgets('info button opens the stats page', (tester) async {
      useSurface(tester, size: const Size(375, 1400));
      final repo = AiSessionRepository(db);
      final id = await repo.startSession(_session(DateTime(2026, 5, 2)));
      final turn = await repo.startTurn(_turn(id));
      await repo.updateTurn(turn, _finished());
      await tester.pumpWidget(chatApp(id));
      await tester.pumpAndSettle();
      await tester.tap(info);
      await tester.pumpAndSettle();
      expect(find.text('Session info'), findsWidgets);
      expect(find.text('Average speed'), findsOneWidget);
      expect(find.text('Show prompt'), findsOneWidget);
      expect(find.textContaining('First token'), findsOneWidget);
    }, variant: _platforms);

    testWidgets('shows each status in plain words', (tester) async {
      useSurface(tester, size: const Size(375, 1400));
      final repo = AiSessionRepository(db);
      final id = await repo.startSession(_session(DateTime(2026, 5, 2)));
      Future<void> add(int minute, String status, {String? error}) async {
        final turn = await repo.startTurn(
          _turn(id, at: DateTime(2026, 5, 1, 12, minute)),
        );
        await repo.updateTurn(
          turn,
          AiTurnsCompanion(
            status: Value(status),
            reply: const Value('Some reply'),
            error: Value(error),
          ),
        );
      }

      await add(0, TurnStatus.complete);
      await add(1, TurnStatus.stopped);
      await add(2, TurnStatus.running);
      await add(3, TurnStatus.failed, error: 'Out of memory');
      await tester.pumpWidget(chatApp(id));
      await tester.pumpAndSettle();
      expect(find.text('Stopped'), findsOneWidget);
      expect(find.text('Interrupted'), findsOneWidget);
      final failure = tester.widget<Text>(find.text('Out of memory'));
      expect(failure.style?.color, AppColors.danger);
      expect(find.text('Complete'), findsNothing);
      expect(find.text('2026-05-01 12:00'), findsOneWidget);
    }, variant: _platforms);

    testWidgets('splits turns more than 10 minutes apart', (tester) async {
      useSurface(tester, size: const Size(375, 1400));
      final repo = AiSessionRepository(db);
      final id = await repo.startSession(_session(DateTime(2026, 5, 2)));
      for (final minute in [0, 5, 30]) {
        await repo.startTurn(_turn(id, at: DateTime(2026, 5, 1, 12, minute)));
      }
      await tester.pumpWidget(chatApp(id));
      await tester.pumpAndSettle();
      expect(find.text('2026-05-01 12:00'), findsOneWidget);
      expect(find.text('2026-05-01 12:05'), findsNothing);
      expect(find.text('2026-05-01 12:30'), findsOneWidget);
    }, variant: _platforms);

    testWidgets('empty reply shows only the note', (tester) async {
      useSurface(tester);
      final repo = AiSessionRepository(db);
      final id = await repo.startSession(_session(DateTime(2026, 5, 2)));
      final turn = await repo.startTurn(_turn(id));
      await repo.updateTurn(
        turn,
        const AiTurnsCompanion(status: Value(TurnStatus.stopped)),
      );
      await tester.pumpWidget(chatApp(id));
      await tester.pumpAndSettle();
      expect(find.text('Stopped'), findsOneWidget);
      final semantics = tester.ensureSemantics();
      expect(find.bySemanticsLabel(RegExp('Model replied')), findsNothing);
      semantics.dispose();
    }, variant: _platforms);

    testWidgets('no turns shows an empty state with the info button', (
      tester,
    ) async {
      useSurface(tester);
      final id = await AiSessionRepository(db)
          .startSession(_session(DateTime(2026, 5, 2)));
      await tester.pumpWidget(chatApp(id));
      await tester.pumpAndSettle();
      expect(find.text('No messages'), findsOneWidget);
      expect(info, findsOneWidget);
    }, variant: _platforms);

    testWidgets('missing session hides the info button', (tester) async {
      useSurface(tester);
      await tester.pumpWidget(chatApp(999));
      await tester.pumpAndSettle();
      expect(find.text('Session not found'), findsOneWidget);
      expect(info, findsNothing);
    }, variant: _platforms);

    testWidgets('large text lays out on a small screen', (tester) async {
      useSurface(tester, textScale: 2);
      final repo = AiSessionRepository(db);
      final id = await repo.startSession(_session(DateTime(2026, 5, 2)));
      final turn = await repo.startTurn(_turn(id));
      await repo.updateTurn(
        turn,
        const AiTurnsCompanion(
          status: Value(TurnStatus.complete),
          reply: Value(
            '1. **Spider-Man: No Way Home (2021)** - a very long reason that '
            'needs several lines to fit on a narrow phone screen',
          ),
        ),
      );
      await tester.pumpWidget(chatApp(id));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.textContaining('Spider-Man'), findsOneWidget);
    }, variant: _platforms);
  });

  testWidgets('session tile previews the latest reply', (tester) async {
    useSurface(tester);
    final repo = AiSessionRepository(db);
    final id = await repo.startSession(_session(DateTime(2026, 5, 2)));
    await repo.startSession(_session(DateTime(2026, 6, 2), model: 'b'));
    final turn = await repo.startTurn(_turn(id));
    await repo.updateTurn(turn, _finished());
    await tester.pumpWidget(app(const SessionsPage()));
    await tester.pumpAndSettle();
    expect(find.text('A reply'), findsOneWidget);
    expect(find.text('No replies'), findsOneWidget);
    expect(find.textContaining('tokens/s'), findsNothing);
    expect(find.textContaining('GPU'), findsNothing);
  }, variant: _platforms);
}

AiSessionsCompanion _session(DateTime at, {String model = 'a'}) =>
    AiSessionsCompanion.insert(
      uid: 'u${at.microsecondsSinceEpoch}$model',
      startedAt: at,
      modelId: model,
      modelFile: '$model.bin',
      modelSizeBytes: 300 << 20,
      requestedBackend: 'gpu',
      platform: 'android',
      osVersion: 'Test 1',
    );

AiTurnsCompanion _turn(int session, {DateTime? at}) => AiTurnsCompanion.insert(
  sessionId: session,
  createdAt: at ?? DateTime(2026, 5, 1, 12),
  mediaType: 'movie',
  prompt: 'the prompt text',
  contextTitles:
      '[{"id":1,"type":"movie","title":"Heat","year":1995,"rating":5}]',
  status: TurnStatus.running,
  maxOutputTokens: 512,
);

AiTurnsCompanion _finished() => const AiTurnsCompanion(
  status: Value(TurnStatus.complete),
  reply: Value('A reply'),
  inputTokens: Value(100),
  outputTokens: Value(21),
  ttftMs: Value(1000),
  durationMs: Value(3000),
  memoryPeakBytes: Value(500 << 20),
);
