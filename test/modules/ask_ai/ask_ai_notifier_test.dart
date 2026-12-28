import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movies_app/core/database/ai_sessions_database.dart';
import 'package:movies_app/core/device/device_info_provider.dart';
import 'package:movies_app/core/device/network_info_provider.dart';
import 'package:movies_app/modules/ask_ai/models/ask_ai_prompt.dart';
import 'package:movies_app/modules/ask_ai/models/ask_ai_state.dart';
import 'package:movies_app/modules/ask_ai/models/chat_message.dart';
import 'package:movies_app/modules/ask_ai/models/llm_types.dart';
import 'package:movies_app/modules/ask_ai/models/model_fit.dart';
import 'package:movies_app/modules/ask_ai/models/session_stats.dart';
import 'package:movies_app/modules/ask_ai/models/title_ref.dart';
import 'package:movies_app/modules/ask_ai/providers/ai_session_providers.dart';
import 'package:movies_app/modules/ask_ai/providers/llm_runtime_provider.dart';
import 'package:movies_app/modules/ask_ai/repo/ai_session_repository.dart';
import 'package:movies_app/modules/ask_ai/view_models/ask_ai.dart';
import 'package:movies_app/modules/ask_ai/view_models/ask_ai_live.dart';
import 'package:movies_app/shared/titles/models/title_view.dart';
import 'package:movies_app/shared/titles/providers/title_repository_provider.dart';

import '../../support/fakes.dart';

class _Rig {
  _Rig({
    List<TitleView>? watched,
    FakeLlmRuntime? runtime,
    List<TitleView>? suggestions,
    FakeDeviceInfo? device,
    FakeNetworkInfo? network,
  }) : runtime = runtime ?? FakeLlmRuntime(),
       device = device ?? FakeDeviceInfo(),
       network = network ?? FakeNetworkInfo(),
       titles = FakeTitles(
         watched ?? [fakeTitle(1, watched: true, rating: 5)],
         suggestions:
             suggestions ?? [for (var i = 11; i <= 14; i++) fakeTitle(i)],
       ),
       db = AiSessionsDatabase(NativeDatabase.memory()) {
    repo = AiSessionRepository(db);
    container = ProviderContainer(
      overrides: [
        llmRuntimeProvider.overrideWithValue(this.runtime),
        deviceInfoProvider.overrideWithValue(this.device),
        networkInfoProvider.overrideWithValue(this.network),
        aiSessionRepositoryProvider.overrideWith((ref) async => repo),
        titleRepositoryProvider.overrideWith((ref) async => titles),
      ],
    );
    container.listen(askAiProvider, (_, _) {});
  }

  final FakeLlmRuntime runtime;
  final FakeDeviceInfo device;
  final FakeNetworkInfo network;
  final FakeTitles titles;
  final AiSessionsDatabase db;
  late final AiSessionRepository repo;
  late final ProviderContainer container;

  AskAi get notifier => container.read(askAiProvider.notifier);
  AskAiState get state => container.read(askAiProvider);

  Future<void> ready() async {
    await notifier.initialize();
    expect(state.phase, AskAiPhase.ready);
  }

  Future<List<SessionRecord>> records() => repo.sessions();

  Future<void> dispose() async {
    container.dispose();
    await pumpEventQueue();
    await db.close();
  }
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  TestWidgetsFlutterBinding.ensureInitialized();
  late _Rig rig;

  tearDown(() => rig.dispose());

  test('initialize loads once and records the session', () async {
    rig = _Rig();
    final first = rig.notifier.initialize();
    final second = rig.notifier.initialize();
    await Future.wait([first, second]);
    expect(rig.runtime.loadCalls, 1);
    expect(rig.runtime.readyCalls, 1);
    expect(rig.state.loadedBackend, AskAiBackend.gpu);
    expect(rig.state.memoryAfterLoad, 900);
    final session = (await rig.records()).single.session;
    expect(session.modelId, 'a');
    expect(session.activeBackend, 'gpu');
    expect(session.contextTokens, 4096);
    expect(session.downloadMs, isNull);
    expect(session.loadMs, isNotNull);
    expect(session.memoryLoadedBytes, 900);
  });

  test('a fallback backend is reported', () async {
    rig = _Rig(runtime: FakeLlmRuntime(loadedBackend: AskAiBackend.cpu));
    await rig.ready();
    expect(rig.state.fellBack, isTrue);
  });

  test('download shows progress and a cancel returns to idle', () async {
    final runtime = FakeLlmRuntime(installed: false)
      ..installProgress.addAll([10, 55])
      ..installGate = Completer<void>();
    rig = _Rig(runtime: runtime);
    final work = rig.notifier.initialize();
    await pumpEventQueue();
    expect(rig.state.phase, AskAiPhase.downloading);
    expect(rig.state.downloadPercent, 55);
    rig.notifier.cancelDownload();
    await work;
    expect(rig.state.phase, AskAiPhase.idle);
    expect(rig.state.notice, isNull);
    final session = (await rig.records()).single.session;
    expect(session.endReason, EndReason.unloaded);
    runtime
      ..installGate = null
      ..installProgress.clear();
    await rig.ready();
    expect(await rig.records(), hasLength(2));
  });

  test('a finished download is timed in the session', () async {
    rig = _Rig(runtime: FakeLlmRuntime(installed: false));
    await rig.ready();
    expect((await rig.records()).single.session.downloadMs, isNotNull);
  });

  test('a failed download offers a retry state', () async {
    rig = _Rig(
      runtime: FakeLlmRuntime(installed: false)
        ..installError = const LlmDownloadFailed('offline', false),
    );
    await rig.notifier.initialize();
    expect(rig.state.phase, AskAiPhase.idle);
    expect(rig.state.notice, AskAiNotice.downloadFailed);
    final session = (await rig.records()).single.session;
    expect(session.endReason, EndReason.loadFailed);
    expect(session.error, 'offline');
  });

  test('a failed load is reported and not stuck busy', () async {
    rig = _Rig(runtime: FakeLlmRuntime()..loadError = const LlmLoadFailed('x'));
    await rig.notifier.initialize();
    expect(rig.state.phase, AskAiPhase.idle);
    expect(rig.state.notice, AskAiNotice.loadFailed);
    expect(rig.state.canInitialize, isTrue);
  });

  test('unload during load closes the model that finishes late', () async {
    final runtime = FakeLlmRuntime()..loadGate = Completer<void>();
    rig = _Rig(runtime: runtime);
    final work = rig.notifier.initialize();
    await pumpEventQueue();
    expect(rig.state.phase, AskAiPhase.loading);
    final unloading = rig.notifier.unload();
    await pumpEventQueue();
    runtime.loadGate!.complete();
    await Future.wait([work, unloading]);
    expect(runtime.sessions.single.closed, isTrue);
    expect(rig.state.phase, AskAiPhase.idle);
    expect(rig.state.loadedBackend, isNull);
  });

  Future<void> reply(String text, {bool close = true}) async {
    final send = rig.notifier.send(text);
    await pumpEventQueue();
    if (close) {
      rig.runtime.sessions.single.reply!.add('ok');
      await rig.runtime.sessions.single.reply!.close();
      await send;
    }
  }

  test('a message saves a running turn, then completes it', () async {
    rig = _Rig();
    await rig.ready();
    final work = rig.notifier.send('Suggest 5 movies');
    await pumpEventQueue();
    var turn = (await rig.records()).single.turns.single;
    expect(turn.status, TurnStatus.running);
    expect(turn.request, 'Suggest 5 movies');
    expect(turn.mediaType, 'movie');
    expect(turn.prompt, startsWith(askAiInstruction));
    expect(turn.prompt, contains('Choose only from this list:'));
    expect(turn.prompt, contains('- Title 11 (2021)'));
    expect(turn.prompt, contains('Pick 5 different titles from the list.'));
    final offered = jsonDecode(turn.contextTitles) as List<dynamic>;
    expect(offered, hasLength(4));
    expect((offered.first as Map)['candidate'], isTrue);
    final session = rig.runtime.sessions.single;
    expect(rig.state.messages.single.text, 'Suggest 5 movies');
    session.reply!.add('Heat (1995) - tense');
    await pumpEventQueue();
    expect(rig.container.read(askAiReplyProvider), 'Heat (1995) - tense');
    await session.reply!.close();
    await work;
    turn = (await rig.records()).single.turns.single;
    expect(turn.status, TurnStatus.complete);
    expect(turn.reply, 'Heat (1995) - tense');
    expect(turn.outputTokens, 30);
    expect(turn.inputTokens, 120);
    expect(turn.tokensEstimated, isFalse);
    expect(turn.memoryPeakBytes, 900);
    expect(rig.state.phase, AskAiPhase.ready);
    expect(rig.state.messages.map((m) => m.fromUser), [true, false]);
    expect(rig.state.messages.last.text, 'Heat (1995) - tense');
    expect(rig.container.read(askAiReplyProvider), '');
    expect(session.instructions.single, askAiInstruction);
    expect(session.prompts.single, isNot(contains('Hint')));
  });

  test('one engine chat remembers every message', () async {
    rig = _Rig();
    await rig.ready();
    await reply('What should I watch tonight?');
    await reply('Something shorter');
    final session = rig.runtime.sessions.single;
    expect(session.instructions, hasLength(1));
    expect(session.prompts, hasLength(2));
    expect(session.prompts.first, contains('Choose only from'));
    expect(session.prompts.last, startsWith('Something shorter'));
    expect(session.prompts.last, contains('Choose only from'));
    final turns = (await rig.records()).single.turns;
    expect(turns.map((t) => t.request), [
      'What should I watch tonight?',
      'Something shorter',
    ]);
    expect(turns.first.prompt, startsWith('You are'));
    expect(turns.last.prompt, startsWith('Something shorter'));
    expect(jsonDecode(turns.first.contextTitles), isNotEmpty);
    expect(jsonDecode(turns.last.contextTitles), isNotEmpty);
    expect(turns.first.randomSeed, turns.last.randomSeed);
    expect(rig.state.messages, hasLength(4));
  });

  test('the kind comes from the message and follow-ups keep it', () async {
    rig = _Rig(
      suggestions: [
        fakeTitle(11),
        fakeTitle(21, type: 'tv'),
      ],
    );
    await rig.ready();
    await reply('Suggest 5 shows');
    await reply('another one');
    await reply('show me a movie');
    await reply('Any good comedy?');
    final turns = (await rig.records()).single.turns;
    expect(turns.map((t) => t.mediaType), ['tv', 'tv', 'movie', 'movie']);
    final prompts = rig.runtime.sessions.single.prompts;
    expect(prompts[1], contains('Pick 1 title from the list.'));
    expect(prompts[2], startsWith('show me a movie'));
  });

  test('a suggestion keeps only the request in the chat history', () async {
    rig = _Rig();
    await rig.ready();
    await reply('Suggest 2 movies');
    await reply('Who directed Heat?');
    final session = rig.runtime.sessions.single;
    expect(session.remembered, ['Suggest 2 movies', null]);
    expect(session.replyKept.first, isNotNull);
    expect(session.replyKept.last, isNull);
  });

  test('a plain question is sent exactly as typed', () async {
    rig = _Rig();
    await rig.ready();
    await reply('Who directed Heat?');
    expect(rig.runtime.sessions.single.prompts.single, 'Who directed Heat?');
    expect(
      jsonDecode((await rig.records()).single.turns.single.contextTitles),
      isEmpty,
    );
  });

  test('blank messages are ignored', () async {
    rig = _Rig();
    await rig.ready();
    await rig.notifier.send('   ');
    expect(rig.runtime.sessions.single.prompts, isEmpty);
    expect(rig.state.messages, isEmpty);
  });

  test('an empty watched list still chats', () async {
    rig = _Rig(watched: const []);
    await rig.ready();
    await reply('hello');
    final session = rig.runtime.sessions.single;
    expect(session.prompts, ['hello']);
  });

  test('both kinds are offered when the kind is open', () async {
    rig = _Rig(
      suggestions: [
        fakeTitle(11),
        fakeTitle(21, type: 'tv'),
      ],
    );
    await rig.ready();
    await reply('Suggest a movie or a show');
    final text = rig.runtime.sessions.single.prompts.single;
    expect(text, contains('- Title 11 (2021)'));
    expect(text, contains('- Title 21 (2021)'));
    expect(text, contains('Pick 3 different titles'));
    expect(rig.titles.asked.map((q) => q.type).toSet(), {'movie', 'tv'});
  });

  test('the request filters reach the candidate query', () async {
    rig = _Rig();
    await rig.ready();
    await reply('Suggest 3 scary Korean movies from 2010');
    final q = rig.titles.asked.first;
    expect(q.genreGroups, [
      [27],
    ]);
    expect(q.language, 'ko');
    expect(q.yearFrom, 2010);
    await reply('something shorter');
    final next = rig.titles.asked.firstWhere((q) => q.maxRuntime == 99);
    expect(next.maxRuntime, 99);
    expect(next.language, 'ko');
    expect(next.genreGroups, [
      [27],
    ]);
  });

  test('titles named in a reply are not offered again', () async {
    rig = _Rig();
    await rig.ready();
    final work = rig.notifier.send('Suggest 2 movies');
    await pumpEventQueue();
    final session = rig.runtime.sessions.single;
    session.reply!.add(
      '- **Title 12** (2021) - fine\n- **Title 13** (2021) - ok',
    );
    await session.reply!.close();
    await work;
    await reply('another one');
    final second = session.prompts.last;
    expect(second, contains('- Title 11 (2021)'));
    expect(second, isNot(contains('Title 12')));
    expect(second, isNot(contains('Title 13')));
  });

  test('no candidates falls back to asking for real titles', () async {
    rig = _Rig(suggestions: const []);
    await rig.ready();
    await reply('Suggest 2 movies');
    final text = rig.runtime.sessions.single.prompts.single;
    expect(text, isNot(contains('Choose only')));
    expect(text, contains('Suggest 2 movies.'));
  });

  test('stop keeps the partial text and the chat usable', () async {
    rig = _Rig();
    await rig.ready();
    final work = rig.notifier.send('Suggest 5 movies');
    await pumpEventQueue();
    rig.runtime.sessions.single.reply!.add('Par');
    await pumpEventQueue();
    await rig.notifier.stop();
    await work;
    expect(rig.state.phase, AskAiPhase.ready);
    expect(rig.state.messages.last.text, 'Par');
    expect(rig.state.messages.last.ending, MessageEnding.stopped);
    expect(rig.runtime.sessions.single.closed, isFalse);
    final turn = (await rig.records()).single.turns.single;
    expect(turn.status, TurnStatus.stopped);
    expect(turn.reply, 'Par');
    await reply('And another?');
    expect(rig.runtime.sessions.single.prompts, hasLength(2));
    expect(rig.runtime.sessions.single.instructions, hasLength(1));
    expect(rig.state.messages.last.ending, MessageEnding.complete);
  });

  test('unload during a reply keeps the messages readable', () async {
    rig = _Rig();
    await rig.ready();
    final work = rig.notifier.send('Suggest 5 movies');
    await pumpEventQueue();
    rig.runtime.sessions.single.reply!.add('Half');
    await pumpEventQueue();
    rig.runtime.memory = 100;
    await rig.notifier.unload();
    await work;
    expect(rig.runtime.sessions.single.closed, isTrue);
    expect(rig.state.phase, AskAiPhase.idle);
    expect(rig.state.messages.map((m) => m.text), ['Suggest 5 movies', 'Half']);
    final record = (await rig.records()).single;
    expect(record.turns.single.status, TurnStatus.stopped);
    expect(record.turns.single.reply, 'Half');
    expect(record.session.endReason, EndReason.unloaded);
    expect(record.session.memoryAfterUnloadBytes, 100);
  });

  test('a failed reply keeps the partial text and can be retried', () async {
    rig = _Rig();
    await rig.ready();
    final work = rig.notifier.send('Suggest 5 movies');
    await pumpEventQueue();
    // Closed by the session close.
    // ignore: close_sinks
    final stream = rig.runtime.sessions.single.reply!;
    stream.add('Some');
    await pumpEventQueue();
    stream.addError(const LlmGenerationFailed('boom'));
    await work;
    expect(rig.state.phase, AskAiPhase.ready);
    expect(rig.state.messages.last.ending, MessageEnding.failed);
    final turn = (await rig.records()).single.turns.single;
    expect(turn.status, TurnStatus.failed);
    expect(turn.reply, 'Some');
    expect(turn.error, 'boom');
    final again = rig.notifier.retry();
    await pumpEventQueue();
    expect(rig.state.messages.map((m) => m.text), ['Suggest 5 movies']);
    rig.runtime.sessions.single.reply!.add('Ok');
    await rig.runtime.sessions.single.reply!.close();
    await again;
    expect(rig.state.messages.last.text, 'Ok');
    expect(rig.state.messages.last.ending, MessageEnding.complete);
    expect(rig.runtime.sessions.single.prompts, hasLength(2));
  });

  test('a context limit ends the chat with a note', () async {
    rig = _Rig();
    await rig.ready();
    final work = rig.notifier.send('Suggest 5 movies');
    await pumpEventQueue();
    rig.runtime.sessions.single.reply!.addError(const LlmContextLimit());
    await work;
    expect(rig.state.chatFull, isTrue);
    expect(rig.state.messages.last.ending, MessageEnding.full);
    expect(rig.state.messages.last.noteText, 'This chat is full');
    expect(
      (await rig.records()).single.turns.single.status,
      TurnStatus.contextLimit,
    );
    await rig.notifier.send('more');
    expect(rig.runtime.sessions.single.prompts, hasLength(1));
    await rig.notifier.newChat();
    expect(rig.state.chatFull, isFalse);
    expect(rig.state.messages, isEmpty);
  });

  test('new chat keeps the model and starts a fresh row', () async {
    rig = _Rig();
    await rig.ready();
    await reply('hello');
    await rig.notifier.newChat();
    expect(rig.runtime.loadCalls, 1);
    expect(rig.state.phase, AskAiPhase.ready);
    expect(rig.state.messages, isEmpty);
    expect(rig.runtime.sessions.single.endChatCalls, 1);
    var records = await rig.records();
    expect(records, hasLength(2));
    final fresh = records.firstWhere((r) => r.session.endedAt == null).session;
    final old = records.firstWhere((r) => r.session.endedAt != null).session;
    expect(old.endReason, EndReason.newChat);
    expect(old.endedAt, isNotNull);
    expect(fresh.endedAt, isNull);
    expect(fresh.modelId, old.modelId);
    expect(fresh.activeBackend, old.activeBackend);
    expect(fresh.loadMs, isNull);
    expect(fresh.downloadMs, isNull);
    expect(rig.state.sessionId, fresh.id);
    await reply('second chat');
    expect(rig.runtime.sessions.single.instructions, hasLength(2));
    records = await rig.records();
    expect(records.map((r) => r.turns.length), [1, 1]);
  });

  test('an empty chat row is dropped; one with load stats stays', () async {
    rig = _Rig();
    await rig.ready();
    await rig.notifier.newChat();
    expect(await rig.records(), hasLength(2));
    await rig.notifier.newChat();
    final records = await rig.records();
    expect(records, hasLength(2));
    expect(records.where((r) => r.session.loadMs != null), hasLength(1));
  });

  test('background unloads and the chat stays readable', () async {
    rig = _Rig();
    await rig.ready();
    await reply('hello');
    await rig.notifier.onBackground();
    expect(rig.state.phase, AskAiPhase.idle);
    expect(rig.state.messages, hasLength(2));
    await rig.notifier.initialize();
    expect(rig.state.phase, AskAiPhase.ready);
    expect(rig.state.messages, isEmpty);
    expect(rig.runtime.loadCalls, 2);
  });

  test('switching model stops the reply, then loads a new chat', () async {
    rig = _Rig();
    await rig.ready();
    final work = rig.notifier.send('Suggest 5 movies');
    await pumpEventQueue();
    rig.runtime.sessions.single.reply!.add('Par');
    await pumpEventQueue();
    final switching = rig.notifier.switchTo(modelId: 'b');
    await Future.wait([work, switching]);
    expect(rig.runtime.sessions.first.closed, isTrue);
    expect(rig.state.modelId, 'b');
    expect(rig.state.phase, AskAiPhase.ready);
    expect(rig.state.messages, isEmpty);
    expect(rig.state.previousModelId, isNull);
    final records = await rig.records();
    expect(records, hasLength(2));
    final first = records.firstWhere((r) => r.session.modelId == 'a');
    expect(first.turns.single.reply, 'Par');
    expect(first.session.endReason, EndReason.switched);
  });

  test(
    'a failed switch keeps the old messages and offers the old model',
    () async {
      rig = _Rig();
      await rig.ready();
      await reply('hello');
      rig.runtime.loadError = const LlmLoadFailed('x');
      await rig.notifier.switchTo(modelId: 'b');
      expect(rig.state.phase, AskAiPhase.idle);
      expect(rig.state.notice, AskAiNotice.loadFailed);
      expect(rig.state.messages, hasLength(2));
      expect(rig.state.previousModelId, 'a');
      rig.runtime.loadError = null;
      await rig.notifier.restorePrevious();
      expect(rig.state.phase, AskAiPhase.ready);
      expect(rig.state.modelId, 'a');
      expect(rig.state.messages, isEmpty);
    },
  );

  test('a cancelled switch keeps the old messages', () async {
    rig = _Rig();
    await rig.ready();
    await reply('hello');
    rig.runtime.installed = false;
    rig.runtime.installGate = Completer<void>();
    final switching = rig.notifier.switchTo(backend: AskAiBackend.cpu);
    await pumpEventQueue();
    rig.runtime.installed = false;
    expect(rig.state.phase, AskAiPhase.downloading);
    rig.notifier.cancelDownload();
    await switching;
    expect(rig.state.phase, AskAiPhase.idle);
    expect(rig.state.messages, hasLength(2));
    expect(rig.state.previousBackend, AskAiBackend.gpu);
  });

  test('the live rate is throttled and the final one is exact', () async {
    rig = _Rig();
    await rig.ready();
    final readings = <RateReading?>[];
    rig.container.listen(askAiRateProvider, (_, next) => readings.add(next));
    final work = rig.notifier.send('hello');
    await pumpEventQueue();
    final stream = rig.runtime.sessions.single.reply!;
    for (var i = 0; i < 20; i++) {
      stream.add('a');
    }
    await pumpEventQueue();
    expect(readings.length, lessThanOrEqualTo(1));
    await Future<void>.delayed(const Duration(milliseconds: 350));
    stream.add('b');
    await pumpEventQueue();
    expect(readings.where((r) => r?.approximate ?? false), isNotEmpty);
    await stream.close();
    await work;
    expect(readings.last, isNotNull);
    expect(readings.last!.approximate, isFalse);
  });

  test('dispose releases a loaded model', () async {
    rig = _Rig();
    await rig.ready();
    rig.container.dispose();
    await pumpEventQueue();
    expect(rig.runtime.sessions.single.closed, isTrue);
  });

  test('a suggestion message lists the candidates to choose from', () {
    final text = buildAskAiMessage(
      'Suggest 2 movies',
      kind: AskKind.movie,
      suggestion: true,
      candidates: const [
        TitleRef(id: 1, type: 'movie', title: 'Heat', year: 1995),
        TitleRef(id: 2, type: 'movie', title: 'Alien'),
      ],
    );
    expect(
      text,
      'Suggest 2 movies\n\nChoose only from this list:\n- Heat (1995)\n'
      '- Alien\n\nPick 2 different titles from the list. Write one per '
      'line, like this: - **Title** (year) - one short reason to watch it, '
      'about its story or mood.',
    );
    expect(buildAskAiMessage('hi', kind: AskKind.any, suggestion: false), 'hi');
  });

  test('the count is asked, one for another, three for any kind', () {
    expect(askSuggestionCount('Suggest 4 films', AskKind.movie), 4);
    expect(askSuggestionCount('another one', AskKind.tv), 1);
    expect(askSuggestionCount('suggest something', AskKind.any), 3);
    expect(askSuggestionCount('suggest shows', AskKind.tv), 5);
  });

  test('kind and count are read from the message', () {
    expect(askKindOf('show me a movie'), AskKind.movie);
    expect(askKindOf('Suggest 5 shows'), AskKind.tv);
    expect(askKindOf('a good TV series'), AskKind.tv);
    expect(askKindOf('Suggest a show like Severance'), AskKind.tv);
    expect(askKindOf('a movie or a show?'), AskKind.any);
    expect(askKindOf('another one'), AskKind.any);
    expect(askKindOf('Can you show me something'), AskKind.any);
    expect(askKindOf('FILMS please'), AskKind.movie);
    expect(askKindOf('moviestar'), AskKind.any);
    expect(askCountOf('Suggest 5 movies'), 5);
    expect(askCountOf('give me three good films'), 3);
    expect(askCountOf('a 1995 film'), isNull);
    expect(askCountOf('What should I watch tonight?'), isNull);
  });

  test('dispose releases a loaded model', () async {
    rig = _Rig();
    await rig.ready();
    rig.container.dispose();
    await pumpEventQueue();
    expect(rig.runtime.sessions.single.closed, isTrue);
  });

  test('recovery closes leftover running turns and open sessions', () async {
    rig = _Rig();
    final session = await rig.repo.startSession(
      AiSessionsCompanion.insert(
        uid: 'u${DateTime.now().microsecondsSinceEpoch}',
        startedAt: DateTime(2026),
        modelId: 'a',
        modelFile: 'a.bin',
        modelSizeBytes: 1,
        requestedBackend: 'gpu',
        platform: 'android',
        osVersion: '1',
      ),
    );
    await rig.repo.startTurn(
      AiTurnsCompanion.insert(
        sessionId: session,
        createdAt: DateTime(2026),
        mediaType: 'movie',
        prompt: 'p',
        contextTitles: '[]',
        status: TurnStatus.running,
        maxOutputTokens: 512,
      ),
    );
    await rig.repo.recoverInterrupted();
    final record = (await rig.records()).single;
    expect(record.session.endReason, EndReason.interrupted);
    expect(record.turns.single.status, TurnStatus.failed);
    expect(record.turns.single.prompt, 'p');
  });

  group('device and storage', () {
    test('the phone size preselects a downloaded model', () async {
      rig = _Rig(
        runtime: FakeLlmRuntime()..installedModels = {'b'},
        device: FakeDeviceInfo(ramBytes: 8 << 30, freeBytes: 5 << 30),
      );
      await rig.notifier.refreshDownloaded();
      expect(rig.state.ramGb, 8);
      expect(rig.state.freeBytes, 5 << 30);
      expect(rig.state.downloaded, {'b'});
      expect(rig.state.modelId, 'b');
    });

    test('a pick by the user is not overridden', () async {
      rig = _Rig(runtime: FakeLlmRuntime()..installedModels = {'b'});
      await rig.notifier.selectModel('c');
      await rig.notifier.refreshDownloaded();
      expect(rig.state.modelId, 'c');
    });

    test('a failing RAM read does not stop the other reads', () async {
      rig = _Rig(
        runtime: FakeLlmRuntime()..installedModels = {'b'},
        device: FakeDeviceInfo(freeBytes: 123)..ramError = StateError('x'),
      );
      await rig.notifier.refreshDownloaded();
      expect(rig.state.ramGb, isNull);
      expect(rig.state.freeBytes, 123);
      expect(rig.state.downloaded, {'b'});
    });

    test('a download without room is blocked and leaves no session', () async {
      const need = (300 << 20) + storageHeadroomBytes;
      rig = _Rig(
        runtime: FakeLlmRuntime(installed: false),
        device: FakeDeviceInfo(freeBytes: need - 1),
      );
      await rig.notifier.initialize();
      expect(rig.state.phase, AskAiPhase.idle);
      expect(rig.state.notice, AskAiNotice.lowStorage);
      expect(rig.runtime.installCalls, isEmpty);
      expect(await rig.records(), isEmpty);
    });

    test('an exact fit downloads', () async {
      const need = (300 << 20) + storageHeadroomBytes;
      rig = _Rig(
        runtime: FakeLlmRuntime(installed: false),
        device: FakeDeviceInfo(freeBytes: need),
      );
      await rig.ready();
      expect(rig.state.notice, isNull);
      expect(rig.runtime.installCalls, ['a']);
    });

    test('an installed model needs no free space', () async {
      rig = _Rig(device: FakeDeviceInfo(freeBytes: 1));
      await rig.ready();
    });
  });

  group('backends', () {
    FakeLlmRuntime split() => FakeLlmRuntime()
      ..backendsByModel = {
        'a': [AskAiBackend.cpu],
        'b': [AskAiBackend.cpu, AskAiBackend.gpu],
      };

    test('a model change without a user choice uses that default', () async {
      rig = _Rig(runtime: split());
      expect(rig.state.backend, AskAiBackend.cpu);
      await rig.notifier.selectModel('b');
      expect(rig.state.backend, AskAiBackend.gpu);
      await rig.notifier.selectModel('a');
      expect(rig.state.backend, AskAiBackend.cpu);
      await rig.notifier.selectModel('b');
      expect(rig.state.backend, AskAiBackend.gpu);
      expect(rig.state.availableBackends, contains(rig.state.backend));
    });

    test('a user choice is kept where supported', () async {
      rig = _Rig(runtime: split());
      await rig.notifier.selectModel('b');
      await rig.notifier.selectBackend(AskAiBackend.cpu);
      await rig.notifier.selectModel('a');
      await rig.notifier.selectModel('b');
      expect(rig.state.backend, AskAiBackend.cpu);
    });

    test('a backend the model lacks falls back to its default', () async {
      rig = _Rig(runtime: split());
      await rig.notifier.selectModel('b');
      await rig.notifier.selectBackend(AskAiBackend.gpu);
      await rig.notifier.selectModel('a');
      expect(rig.state.backend, AskAiBackend.cpu);
      await rig.notifier.selectBackend(AskAiBackend.gpu);
      expect(rig.state.backend, AskAiBackend.cpu);
      await rig.notifier.selectModel('b');
      expect(rig.state.backend, AskAiBackend.gpu);
    });

    test('switching to a model ends on a valid backend', () async {
      rig = _Rig(runtime: split());
      await rig.notifier.selectModel('b');
      await rig.ready();
      await rig.notifier.switchTo(modelId: 'a');
      expect(rig.state.modelId, 'a');
      expect(rig.state.backend, AskAiBackend.cpu);
      expect(rig.state.availableBackends, [AskAiBackend.cpu]);
    });

    test('restore brings back the exact previous backend', () async {
      rig = _Rig(runtime: split());
      await rig.notifier.selectModel('b');
      await rig.ready();
      rig.runtime.loadError = const LlmLoadFailed('x');
      await rig.notifier.switchTo(modelId: 'a');
      expect(rig.state.notice, AskAiNotice.loadFailed);
      rig.runtime.loadError = null;
      await rig.notifier.restorePrevious();
      expect(rig.state.modelId, 'b');
      expect(rig.state.backend, AskAiBackend.gpu);
      expect(rig.state.phase, AskAiPhase.ready);
    });
  });

  group('delete', () {
    test('an idle model is removed and the lists refresh', () async {
      rig = _Rig(
        runtime: FakeLlmRuntime()..installedModels = {'a', 'b'},
        device: FakeDeviceInfo(freeBytes: 7),
      );
      await rig.notifier.refreshDownloaded();
      rig.device.freeBytes = 9;
      await rig.notifier.deleteModel('b');
      expect(rig.runtime.uninstalled, ['b']);
      expect(rig.state.downloaded, {'a'});
      expect(rig.state.freeBytes, 9);
      expect(rig.state.deleting, isFalse);
    });

    test('a loaded model is unloaded first and chats stay', () async {
      rig = _Rig();
      await rig.ready();
      await rig.notifier.deleteModel('a');
      expect(rig.runtime.sessions.single.closed, isTrue);
      expect(rig.runtime.uninstalled, ['a']);
      expect(rig.state.phase, AskAiPhase.idle);
      expect(rig.state.modelId, 'a');
      expect(rig.state.deleting, isFalse);
      expect(await rig.records(), hasLength(1));
    });

    test('a failure shows a notice and a later success clears it', () async {
      rig = _Rig(runtime: FakeLlmRuntime()..uninstallError = StateError('x'));
      await rig.notifier.deleteModel('a');
      expect(rig.state.notice, AskAiNotice.deleteFailed);
      expect(rig.state.deleting, isFalse);
      rig.runtime.uninstallError = null;
      await rig.notifier.deleteModel('a');
      expect(rig.state.notice, isNull);
    });

    test('a delete while busy is ignored', () async {
      final runtime = FakeLlmRuntime()..loadGate = Completer<void>();
      rig = _Rig(runtime: runtime);
      final work = rig.notifier.initialize();
      await pumpEventQueue();
      await rig.notifier.deleteModel('b');
      expect(runtime.uninstalled, isEmpty);
      runtime.loadGate!.complete();
      await work;
    });

    test('nothing else runs while a delete is in progress', () async {
      final runtime = FakeLlmRuntime()..uninstallGate = Completer<void>();
      rig = _Rig(runtime: runtime);
      await rig.ready();
      final deleting = rig.notifier.deleteModel('a');
      expect(rig.state.deleting, isTrue);
      await rig.notifier.switchTo(modelId: 'b');
      await rig.notifier.selectModel('c');
      await rig.notifier.deleteModel('c');
      await rig.notifier.restorePrevious();
      await pumpEventQueue();
      runtime.uninstallGate!.complete();
      await deleting;
      await rig.notifier.initialize();
      expect(rig.state.modelId, 'a');
      expect(runtime.uninstalled, ['a']);
      expect(runtime.loadCalls, 2);
      expect(rig.state.deleting, isFalse);
    });

    test('initialize is ignored during a delete', () async {
      final runtime = FakeLlmRuntime()..uninstallGate = Completer<void>();
      rig = _Rig(runtime: runtime);
      final deleting = rig.notifier.deleteModel('a');
      await rig.notifier.initialize();
      expect(runtime.loadCalls, 0);
      runtime.uninstallGate!.complete();
      await deleting;
    });
  });

  group('waiting for Wi-Fi', () {
    test('the download waits, then goes on when Wi-Fi returns', () async {
      rig = _Rig(
        runtime: FakeLlmRuntime(installed: false),
        network: FakeNetworkInfo(wifi: false),
      );
      final work = rig.notifier.initialize();
      await pumpEventQueue();
      expect(rig.state.phase, AskAiPhase.downloading);
      expect(rig.state.waitingForWifi, isTrue);
      expect(rig.runtime.installCalls, isEmpty);
      rig.network.change(true);
      await work;
      expect(rig.state.phase, AskAiPhase.ready);
      expect(rig.state.waitingForWifi, isFalse);
    });

    test('background keeps the wait; cancel ends it cleanly', () async {
      rig = _Rig(
        runtime: FakeLlmRuntime(installed: false),
        network: FakeNetworkInfo(wifi: false),
      );
      final work = rig.notifier.initialize();
      await pumpEventQueue();
      await rig.notifier.onBackground();
      expect(rig.state.phase, AskAiPhase.downloading);
      expect(rig.state.waitingForWifi, isTrue);
      await rig.notifier.cancelLoad();
      await work;
      expect(rig.state.phase, AskAiPhase.idle);
      expect(rig.state.waitingForWifi, isFalse);
      expect(rig.network.hasListener, isFalse);
    });

    test('unload ends the wait', () async {
      rig = _Rig(
        runtime: FakeLlmRuntime(installed: false),
        network: FakeNetworkInfo(wifi: false),
      );
      final work = rig.notifier.initialize();
      await pumpEventQueue();
      await rig.notifier.unload();
      await work;
      expect(rig.state.phase, AskAiPhase.idle);
      expect(rig.state.waitingForWifi, isFalse);
    });
  });
}
