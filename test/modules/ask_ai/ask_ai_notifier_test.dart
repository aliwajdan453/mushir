import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movies_app/core/database/ai_sessions_database.dart';
import 'package:movies_app/core/device/device_info_provider.dart';
import 'package:movies_app/core/device/network_info_provider.dart';
import 'package:movies_app/modules/ask_ai/models/ai_action.dart';
import 'package:movies_app/modules/ask_ai/models/ask_ai_prompt.dart';
import 'package:movies_app/modules/ask_ai/models/ask_ai_state.dart';
import 'package:movies_app/modules/ask_ai/models/chat_message.dart';
import 'package:movies_app/modules/ask_ai/models/llm_types.dart';
import 'package:movies_app/modules/ask_ai/models/model_fit.dart';
import 'package:movies_app/modules/ask_ai/models/search_result.dart';
import 'package:movies_app/modules/ask_ai/models/session_stats.dart';
import 'package:movies_app/modules/ask_ai/providers/ai_session_providers.dart';
import 'package:movies_app/modules/ask_ai/providers/llm_runtime_provider.dart';
import 'package:movies_app/modules/ask_ai/repo/ai_session_repository.dart';
import 'package:movies_app/modules/ask_ai/repo/ask_ai_tools.dart';
import 'package:movies_app/modules/ask_ai/view_models/ask_ai.dart';
import 'package:movies_app/modules/ask_ai/view_models/ask_ai_live.dart';
import 'package:movies_app/shared/titles/models/taste_profile.dart';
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
    FakeTitles? titles,
  }) : runtime = runtime ?? FakeLlmRuntime(),
       device = device ?? FakeDeviceInfo(),
       network = network ?? FakeNetworkInfo(),
       titles =
           titles ??
           FakeTitles(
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
        titleRepositoryProvider.overrideWith((ref) async => this.titles),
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

  /// A scripted turn: the model does [steps], then the app waits for it.
  Future<void> ask(String text, List<FakeStep> steps) {
    rig.runtime.sessions.single.scripts.add(steps);
    return rig.notifier.send(text);
  }

  List<FakeStep> searching([
    Map<String, Object?> args = const {},
    String text = 'Title 11 (2021) - ok',
  ]) => [FakeCall(searchToolName, args), FakeText(text)];

  Future<AiTurn> lastTurn() async => (await rig.records()).single.turns.last;

  test('a message saves a running turn, then completes it', () async {
    rig = _Rig();
    await rig.ready();
    final work = rig.notifier.send('Tell me about Heat');
    await pumpEventQueue();
    var turn = (await rig.records()).single.turns.single;
    expect(turn.status, TurnStatus.running);
    expect(turn.request, 'Tell me about Heat');
    expect(turn.mediaType, 'any');
    expect(turn.prompt, startsWith(askAiInstruction));
    expect(turn.prompt, endsWith('Tell me about Heat'));
    expect(jsonDecode(turn.contextTitles), isEmpty);
    final session = rig.runtime.sessions.single;
    expect(rig.state.messages.single.text, 'Tell me about Heat');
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
    expect(turn.actions, isNull);
    expect(rig.state.phase, AskAiPhase.ready);
    expect(rig.state.messages.map((m) => m.fromUser), [true, false]);
    expect(rig.state.messages.last.text, 'Heat (1995) - tense');
    expect(rig.container.read(askAiReplyProvider), '');
    expect(session.instructions.single, askAiInstruction);
    expect(session.prompts.single, 'Tell me about Heat');
  });

  test('the chat opens with both functions', () async {
    rig = _Rig();
    await rig.ready();
    await reply('hello');
    final tools = rig.runtime.sessions.single.toolLists.single;
    expect(tools.map((t) => t.name), [searchToolName, detailsToolName]);
  });

  test('the model searches and the turn keeps what it did', () async {
    rig = _Rig();
    await rig.ready();
    await ask(
      'Suggest 2 movies',
      searching({
        'kind': 'movie',
        'genres': ['drama'],
      }, '- **Title 11** (2021) - fine'),
    );
    final session = rig.runtime.sessions.single;
    expect(session.prompts.single, 'Suggest 2 movies');
    final result = session.toolResults.single;
    expect(result['found'], 4);
    expect((result['titles']! as List).first, startsWith('**Title 11**'));
    expect(result['answer_format'], contains(askAiPickLine(2)));
    expect(result.containsKey('user_taste'), isFalse);
    final message = rig.state.messages.last;
    expect(message.text, '- **Title 11** (2021) - fine');
    expect(message.candidates, hasLength(4));
    final action = message.actions.single;
    expect(action.type, AiAction.searchType);
    expect(action.outcome, AiActionOutcome.done);
    expect(action.count, 4);
    expect(action.byApp, isFalse);
    expect(action.durationMs, isNotNull);
    expect(action.args['genres'], ['drama']);
    final turn = await lastTurn();
    expect(AiAction.decode(turn.actions), [action]);
    expect(turn.prompt, startsWith(askAiInstruction));
    expect(jsonDecode(turn.contextTitles), hasLength(4));
    expect(rig.container.read(askAiActionsProvider), isEmpty);
    expect(rig.titles.asked.first.genreGroups, [
      [18],
    ]);
  });

  test(
    'the user taste goes to the model, and only when there is some',
    () async {
      rig = _Rig(
        titles: FakeTitles(
          const [],
          suggestions: [fakeTitle(11)],
          liked: [fakeTitle(5, name: 'Heat')],
          reviewed: [
            fakeTitle(6, name: 'Alien', rating: 5, review: 'Dread, in space.'),
          ],
        ),
      );
      await rig.ready();
      await ask('Suggest a movie', searching());
      final taste =
          rig.runtime.sessions.single.toolResults.single['user_taste']!
              as Map<String, Object?>;
      expect(taste[likedKey], ['Heat']);
      expect(taste['reviews'], [
        {'title': 'Alien', 'rating': 5, 'text': 'Dread, in space.'},
      ]);
    },
  );

  group('a reply that names no offered title', () {
    Future<_Rig> turn(String name, String text, {String? second}) async {
      rig = _Rig(suggestions: [fakeTitle(11, name: name)]);
      await rig.ready();
      final session = rig.runtime.sessions.single;
      session.scripts.add(searching({}, text));
      if (second != null) session.scripts.add([FakeText(second)]);
      await rig.notifier.send('Suggest a movie');
      return rig;
    }

    test('is asked again once, and the action says why', () async {
      await turn(
        'Heat',
        'I found a few titles that might appeal to you. Would you like to '
            'see details?',
        second: '**Heat** (2021) - tense',
      );
      expect(rig.runtime.sessions.single.prompts, hasLength(2));
      final message = rig.state.messages.last;
      expect(message.text, '**Heat** (2021) - tense');
      expect(message.actions.single.note, 'Reply named no titles, asked again');
    });

    test('a plain mention counts as naming it', () async {
      await turn(
        'Beetlejuice Beetlejuice',
        'I chose "Beetlejuice Beetlejuice" (2021).',
      );
      expect(rig.runtime.sessions.single.prompts, hasLength(1));
      await turn('Toy Story', 'Toy Story (2021)');
      expect(rig.runtime.sessions.single.prompts, hasLength(1));
      await turn('Toy Story', 'toy story is a great pick');
      expect(rig.runtime.sessions.single.prompts, hasLength(1));
    });

    test('a short or common word needs a year, quotes or bold', () async {
      await turn(
        'It',
        'It is a good night for a movie.',
        second: '**It** (2021) - ok',
      );
      expect(rig.runtime.sessions.single.prompts, hasLength(2));
      await turn('Dark', 'Something dark and tense.', second: '"Dark" (2021)');
      expect(rig.runtime.sessions.single.prompts, hasLength(2));
      await turn('It', 'I chose **It** for you.');
      expect(rig.runtime.sessions.single.prompts, hasLength(1));
      await turn('Dark', 'Try "Dark".');
      expect(rig.runtime.sessions.single.prompts, hasLength(1));
      await turn('Dark', 'Dark (2021) is good.');
      expect(rig.runtime.sessions.single.prompts, hasLength(1));
    });
  });

  group('dislikes last for the chat', () {
    Future<void> goreChat() async {
      rig = _Rig();
      await rig.ready();
      await ask("I can't stand gore", [const FakeText('Noted.')]);
    }

    test('a later search leaves out the keywords, and says so', () async {
      await goreChat();
      rig.titles.asked.clear();
      await ask('Suggest 3 scary comedy movies from the 2010s', searching());
      expect(rig.titles.asked.length, greaterThan(1));
      for (final q in rig.titles.asked) {
        expect(q.excludedKeywords, contains('gore'), reason: '$q');
        expect(q.excludedKeywords, contains('slasher'));
      }
      final result = rig.runtime.sessions.single.toolResults.single;
      expect(
        result['note'],
        contains('Titles with gore were left out, as the user asked.'),
      );
      final action = rig.state.messages.last.actions.single;
      expect(action.args['avoiding'], ['gore']);
      expect(action.label, contains('no gore'));
      expect(action.note ?? '', isNot(contains('App added')));
    });

    test('the fallback search avoids them too', () async {
      await goreChat();
      rig.titles.asked.clear();
      rig.runtime.sessions.single.scripts.add([const FakeText('Picked.')]);
      await ask('Suggest 3 scary movies', [const FakeText('Here you go.')]);
      expect(rig.titles.asked, isNotEmpty);
      expect(
        rig.titles.asked.every((q) => q.excludedKeywords.contains('gore')),
        isTrue,
      );
    });

    test('a disliked genre is excluded for the chat', () async {
      rig = _Rig();
      await rig.ready();
      await ask("I don't like romance", [const FakeText('Noted.')]);
      rig.titles.asked.clear();
      await ask('Suggest 3 movies', searching());
      expect(
        rig.titles.asked.every((q) => q.excludedGenres.contains(10749)),
        isTrue,
      );
    });

    test('an unknown genre or a title is no rule', () async {
      rig = _Rig();
      await rig.ready();
      await ask('I hate musicals', [const FakeText('Noted.')]);
      // The app reads "like The Notebook" as a request, so it searches too.
      rig.runtime.sessions.single.scripts.add([const FakeText('Again.')]);
      await ask("I don't like The Notebook", [const FakeText('Noted.')]);
      rig.titles.asked.clear();
      await ask('Suggest 3 movies', searching());
      final q = rig.titles.asked.first;
      expect(q.excludedKeywords, isEmpty);
      expect(q.excludedGenres, isEmpty);
      expect(rig.state.messages.last.actions.single.args['avoiding'], isNull);
    });

    test('taking it back, or asking for it, removes it', () async {
      await goreChat();
      await ask('Gore is fine', [const FakeText('Ok.')]);
      rig.titles.asked.clear();
      await ask('Suggest 3 movies', searching());
      expect(rig.titles.asked.first.excludedKeywords, isEmpty);
      await ask("I can't stand gore", [const FakeText('Noted.')]);
      rig.titles.asked.clear();
      await ask('Suggest a gory movie', searching());
      expect(rig.titles.asked.first.excludedKeywords, isEmpty);
    });

    test('a new chat forgets them', () async {
      await goreChat();
      await rig.notifier.newChat();
      rig.titles.asked.clear();
      await ask('Suggest 3 movies', searching());
      expect(rig.titles.asked.first.excludedKeywords, isEmpty);
    });

    test('a request with a dislike is searched as normal', () async {
      rig = _Rig();
      await rig.ready();
      await ask(
        'I hate gore, suggest something scary',
        searching({
          'genres': ['horror'],
        }),
      );
      final session = rig.runtime.sessions.single;
      expect(session.toolResults.single['found'], isNotNull);
      expect(rig.titles.asked.first.excludedKeywords, contains('gore'));
      expect(rig.titles.asked.first.genreGroups, [
        [27],
      ]);
    });

    test('a bare dislike gets a note, no search and no action', () async {
      rig = _Rig();
      await rig.ready();
      await ask(
        "I can't stand gore",
        searching({
          'genres': ['horror'],
        }),
      );
      final result = rig.runtime.sessions.single.toolResults.single;
      expect(result['note'], contains('Do not suggest titles'));
      expect(result['note'], contains('gore'));
      expect(result.containsKey('titles'), isFalse);
      expect(rig.titles.asked, isEmpty);
      expect(rig.state.messages.last.actions, isEmpty);
      expect(rig.runtime.sessions.single.prompts, hasLength(1));
    });
  });

  test('a model that cannot use taste gets titles only', () async {
    rig = _Rig(
      titles: FakeTitles(
        const [],
        suggestions: [fakeTitle(11)],
        liked: [fakeTitle(5, name: 'Heat')],
        reviewed: [fakeTitle(6, name: 'Alien', rating: 5, review: 'Dread.')],
      ),
    );
    await rig.notifier.selectModel('b');
    await rig.ready();
    await ask('Suggest a movie', searching());
    final result = rig.runtime.sessions.single.toolResults.single;
    expect(result.containsKey('user_taste'), isFalse);
    expect(result.containsKey('user_profile'), isFalse);
    expect(rig.titles.likedCalls, 0);
  });

  test('the typed number wins over the model count', () async {
    rig = _Rig();
    await rig.ready();
    await ask('Suggest 3 movies', searching({'count': 8}));
    final format =
        rig.runtime.sessions.single.toolResults.single['answer_format']!
            as String;
    expect(format, startsWith(askAiPickLine(3)));
  });

  test('a details call reads one title and offers it', () async {
    final heat = fakeTitle(5, name: 'Heat', review: 'Tense.', rating: 4);
    rig = _Rig(
      titles: FakeTitles(
        const [],
        suggestions: [fakeTitle(11)],
        catalog: {'Heat': heat},
      ),
    );
    await rig.ready();
    await ask('Who is in Heat?', [
      const FakeCall(detailsToolName, {'title': 'Heat'}),
      const FakeText('Al Pacino.'),
    ]);
    final session = rig.runtime.sessions.single;
    final result = session.toolResults.single;
    expect(result['title'], 'Heat');
    expect(result['your_rating'], 4);
    expect(result['your_review'], 'Tense.');
    final message = rig.state.messages.last;
    expect(message.actions.single.type, AiAction.detailsType);
    expect(message.actions.single.outcome, AiActionOutcome.done);
    expect(message.candidates.single.title, 'Heat');
    expect(rig.titles.asked, isEmpty);
  });

  test('a title that is not there is told so', () async {
    rig = _Rig();
    await rig.ready();
    await ask('Who is in Nothing?', [
      const FakeCall(detailsToolName, {'title': 'Nothing'}),
      const FakeText('Sorry.'),
    ]);
    final session = rig.runtime.sessions.single;
    expect(session.toolResults.single, {'error': 'not in the catalog'});
    expect(
      rig.state.messages.last.actions.single.outcome,
      AiActionOutcome.empty,
    );
  });

  test('the fallback drops the reply and sends the found titles', () async {
    rig = _Rig();
    await rig.ready();
    final session = rig.runtime.sessions.single;
    session.scripts
      ..add([const FakeText('Alien and Heat')])
      ..add([const FakeText('- **Title 11** (2021) - fine')]);
    await rig.notifier.send('Suggest 2 movies');
    expect(session.prompts, hasLength(2));
    expect(session.prompts.last, startsWith('Suggest 2 movies'));
    expect(session.prompts.last, contains('Choose only from this list:'));
    expect(session.prompts.last, contains('- **Title 11** (2021)'));
    expect(session.prompts.last, contains(askAiPickLine(2)));
    expect(session.forgetCalls, 1);
    expect(session.remembered, [null, 'Suggest 2 movies']);
    final message = rig.state.messages.last;
    expect(message.text, '- **Title 11** (2021) - fine');
    final action = message.actions.single;
    expect(action.byApp, isTrue);
    expect(action.note, 'Model did not search');
    expect(action.label, startsWith('Model did not search'));
    final turn = await lastTurn();
    expect(turn.prompt, contains('Choose only from this list:'));
    expect(turn.reply, '- **Title 11** (2021) - fine');
    // The dropped reply is not in the history; the request is.
    expect(session.memory.replay.map((e) => e.user), ['Suggest 2 movies']);
    expect(session.memory.replay.single.reply, isNot(contains('Alien')));
  });

  test('a reply that is dropped never reaches the screen', () async {
    rig = _Rig();
    await rig.ready();
    final seen = <String>[];
    rig.container.listen(askAiReplyProvider, (_, next) => seen.add(next));
    final session = rig.runtime.sessions.single;
    session.scripts
      ..add([const FakeText('Alien and Heat')])
      ..add([const FakeText('Real answer')]);
    await rig.notifier.send('Suggest 2 movies');
    expect(seen.where((t) => t.contains('Alien')), isEmpty);
    expect(seen, contains('Real answer'));
  });

  test('a question is not searched for by the app', () async {
    rig = _Rig();
    await rig.ready();
    await ask('Who directed Heat?', [const FakeText('Michael Mann.')]);
    final session = rig.runtime.sessions.single;
    expect(session.prompts, ['Who directed Heat?']);
    expect(rig.state.messages.last.actions, isEmpty);
    expect(rig.titles.asked, isEmpty);
  });

  test('the model arguments are cleaned before the search', () async {
    rig = _Rig();
    await rig.ready();
    await ask(
      'Suggest 3 Korean shows',
      searching({
        'kind': 'Shows',
        'genres': 'Scary, nonsense',
        'year_from': '2020',
        'year_to': 3000,
        'max_minutes': '90',
        'language': 'Korean',
        'keywords': 'ghost, any',
      }),
    );
    final query = rig.titles.asked.first;
    expect(query.type, 'tv');
    expect(query.yearFrom, 2020);
    expect(query.yearTo, isNull);
    expect(query.language, 'ko');
    expect(query.keywords, containsAll(['ghost']));
    final args = rig.state.messages.last.actions.single.args;
    expect(args['genres'], ['horror']);
    expect(args['kind'], 'tv');
    expect(args['language'], 'korean');
  });

  test('a search with no arguments uses what the request says', () async {
    rig = _Rig();
    await rig.ready();
    await ask('Suggest 3 scary Korean movies from 2010', searching());
    final query = rig.titles.asked.first;
    expect(query.genreGroups, [
      [27],
    ]);
    expect(query.language, 'ko');
    expect(query.yearFrom, 2010);
    final action = rig.state.messages.last.actions.single;
    expect(action.byApp, isTrue);
    expect(action.note, 'Model searched without filters');
  });

  test('a follow-up without arguments keeps the earlier filters', () async {
    rig = _Rig();
    await rig.ready();
    await ask('Suggest 3 scary Korean movies from 2010', searching());
    await ask('something shorter', searching());
    final next = rig.titles.asked.firstWhere((q) => q.maxRuntime == 99);
    expect(next.maxRuntime, 99);
    expect(next.language, 'ko');
    expect(next.genreGroups, [
      [27],
    ]);
  });

  test('a second search is allowed only after an empty one', () async {
    rig = _Rig(suggestions: [fakeTitle(21, type: 'tv')]);
    await rig.ready();
    await ask('Suggest 3 scary ones', [
      const FakeCall(searchToolName, {'kind': 'movie'}),
      const FakeCall(searchToolName, {'kind': 'tv'}),
      const FakeText('Title 21 fits.'),
    ]);
    final session = rig.runtime.sessions.single;
    expect(session.toolResults.first['found'], 0);
    expect(session.toolResults.last['found'], 1);
    expect(rig.state.messages.last.actions.map((a) => a.outcome), [
      AiActionOutcome.empty,
      AiActionOutcome.done,
    ]);
    expect(session.rebuilds, [null]);
  });

  test('a repeated search is refused with data', () async {
    rig = _Rig();
    await rig.ready();
    await ask('Suggest 3 movies', [
      const FakeCall(searchToolName),
      const FakeCall(searchToolName, {'kind': 'tv'}),
      const FakeText('Title 11 fits.'),
    ]);
    final session = rig.runtime.sessions.single;
    expect(session.toolResults.last['note'], contains('already searched'));
    expect(rig.state.messages.last.actions, hasLength(1));
    expect(rig.titles.asked, hasLength(1));
  });

  test('calls past the cap are refused', () async {
    rig = _Rig();
    await rig.ready();
    await ask('Who is in Heat?', [
      for (var i = 0; i < 4; i++)
        const FakeCall(detailsToolName, {'title': 'x'}),
      const FakeText('Title 11 (2021) fits.'),
    ]);
    final session = rig.runtime.sessions.single;
    expect(session.toolResults.last['error'], contains('Too many calls'));
    expect(rig.state.messages.last.actions, hasLength(3));
  });

  test('text before a call is not the answer', () async {
    rig = _Rig();
    await rig.ready();
    final seen = <String>[];
    rig.container.listen(askAiReplyProvider, (_, next) => seen.add(next));
    await ask('Suggest 2 movies', [
      const FakeText('Let me search. '),
      ...searching({}, 'The answer: Title 11 (2021)'),
    ]);
    expect(rig.state.messages.last.text, 'The answer: Title 11 (2021)');
    expect((await lastTurn()).reply, 'The answer: Title 11 (2021)');
    expect(seen.where((t) => t.contains('Let me')), isEmpty);
  });

  test('an error in the search goes to the model and the app tries', () async {
    final titles = FakeTitles(
      const [],
      suggestions: [fakeTitle(11)],
      failSearch: true,
    );
    rig = _Rig(titles: titles);
    await rig.ready();
    final session = rig.runtime.sessions.single;
    await ask('Suggest 2 movies', searching({}, 'Sorry, nothing.'));
    expect(session.toolResults.single['error'], contains('search failed'));
    final actions = rig.state.messages.last.actions;
    expect(actions.first.outcome, AiActionOutcome.failed);
    expect(actions.first.note, 'The search failed');
    expect(rig.state.messages.last.text, 'Sorry, nothing.');
    expect(rig.state.phase, AskAiPhase.ready);
  });

  test('stop during a search fails the action and ends cleanly', () async {
    rig = _Rig();
    await rig.ready();
    rig.titles.searchGate = Completer<void>();
    final work = ask('Suggest 2 movies', searching());
    await pumpEventQueue();
    expect(
      rig.container.read(askAiActionsProvider).single.outcome,
      AiActionOutcome.running,
    );
    await rig.notifier.stop();
    await work;
    rig.titles.searchGate!.complete();
    await pumpEventQueue();
    final message = rig.state.messages.last;
    expect(message.ending, MessageEnding.stopped);
    expect(message.actions.single.outcome, AiActionOutcome.failed);
    expect(message.actions.single.note, 'Stopped');
    final turn = await lastTurn();
    expect(turn.status, TurnStatus.stopped);
    expect(AiAction.decode(turn.actions).single.note, 'Stopped');
    expect(rig.runtime.sessions.single.prompts, hasLength(1));
    expect(rig.state.phase, AskAiPhase.ready);
    expect(rig.container.read(askAiActionsProvider), isEmpty);
    await ask('hello', [const FakeText('Hi')]);
    expect(rig.state.messages.last.text, 'Hi');
  });

  test('stop between two passes keeps the finished action', () async {
    rig = _Rig();
    await rig.ready();
    final gate = Completer<void>();
    final work = ask('Suggest 2 movies', [
      const FakeCall(searchToolName),
      FakeWait(gate),
      const FakeText('late'),
    ]);
    await pumpEventQueue();
    await rig.notifier.stop();
    await work;
    final message = rig.state.messages.last;
    expect(message.ending, MessageEnding.stopped);
    expect(message.actions.single.outcome, AiActionOutcome.done);
    expect(rig.runtime.sessions.single.prompts, hasLength(1));
    expect((await lastTurn()).status, TurnStatus.stopped);
  });

  test('a new chat during a search leaves nothing behind', () async {
    rig = _Rig();
    await rig.ready();
    rig.titles.searchGate = Completer<void>();
    final work = ask('Suggest 2 movies', searching());
    await pumpEventQueue();
    final fresh = rig.notifier.newChat();
    await pumpEventQueue();
    rig.titles.searchGate!.complete();
    await Future.wait([work, fresh]);
    expect(rig.state.messages, isEmpty);
    expect(rig.state.phase, AskAiPhase.ready);
    expect(rig.container.read(askAiActionsProvider), isEmpty);
    expect(rig.container.read(askAiReplyProvider), '');
    await ask('hello', [const FakeText('Hi')]);
    expect(rig.state.messages.last.actions, isEmpty);
  });

  test('unload during a search ends cleanly', () async {
    rig = _Rig();
    await rig.ready();
    rig.titles.searchGate = Completer<void>();
    final work = ask('Suggest 2 movies', searching());
    await pumpEventQueue();
    final unloading = rig.notifier.unload();
    await pumpEventQueue();
    rig.titles.searchGate!.complete();
    await Future.wait([work, unloading]);
    expect(rig.state.phase, AskAiPhase.idle);
    expect(rig.runtime.sessions.single.closed, isTrue);
    final turn = await lastTurn();
    expect(turn.status, TurnStatus.stopped);
    expect(
      AiAction.decode(turn.actions).single.outcome,
      AiActionOutcome.failed,
    );
  });

  test('hitting the call cap with no answer is said so', () async {
    rig = _Rig();
    await rig.ready();
    await ask('Who is in Heat?', [
      const FakeCall(detailsToolName, {'title': 'Heat'}),
      const FakeLimit(),
    ]);
    final message = rig.state.messages.last;
    expect(message.ending, MessageEnding.failed);
    expect(message.noteText, 'The model kept searching and did not answer.');
  });

  test('earlier messages stay in the chat after a suggestion', () async {
    rig = _Rig();
    await rig.ready();
    final session = rig.runtime.sessions.single;
    await ask("I can't stand gore", [const FakeText('Noted.')]);
    await ask('Suggest 2 movies', searching({}, '- **Title 11** (2021) - ok'));
    await ask('thanks', [const FakeText('Welcome')]);
    expect(session.rebuilds[0], isNull);
    expect(session.rebuilds[1], isNull);
    final replayed = session.rebuilds[2]!;
    expect(replayed.map((e) => e.user), [
      "I can't stand gore",
      'Suggest 2 movies',
    ]);
    expect(replayed.last.reply, 'I suggested Title 11 (2021).');
    expect(session.prompts[1], 'Suggest 2 movies');
  });

  test('the chat is rebuilt only after a turn that used a tool', () async {
    rig = _Rig();
    await rig.ready();
    final session = rig.runtime.sessions.single;
    await ask('hello', [const FakeText('Hi')]);
    await ask('how are you', [const FakeText('Fine')]);
    await ask('Who is in Heat?', [
      const FakeCall(detailsToolName, {'title': 'x'}),
      const FakeText('Nobody'),
    ]);
    await ask('and now', [const FakeText('Ok')]);
    await ask('and again', [const FakeText('Ok')]);
    expect(session.rebuilds.map((r) => r != null), [
      false,
      false,
      false,
      true,
      false,
    ]);
  });

  test('a stopped reply is rebuilt from the history next time', () async {
    rig = _Rig();
    await rig.ready();
    final session = rig.runtime.sessions.single;
    final work = rig.notifier.send('hello');
    await pumpEventQueue();
    session.reply!.add('Par');
    await pumpEventQueue();
    await rig.notifier.stop();
    await work;
    await ask('again', [const FakeText('Ok')]);
    expect(session.rebuilds.last, isNotNull);
  });

  test('the context use follows each reply and resets', () async {
    rig = _Rig();
    await rig.ready();
    expect(rig.state.contextUsed, isNull);
    await reply('hello');
    expect(rig.state.contextUsed, 800);
    expect(rig.state.contextWindow, 4096);
    rig.runtime.sessions.single.contextUsedValue = null;
    await reply('again');
    expect(rig.state.contextUsed, 150);
    await rig.notifier.newChat();
    expect(rig.state.contextUsed, isNull);
    expect(rig.state.contextWindow, isNull);
    await reply('hello');
    expect(rig.state.contextUsed, 150);
    await rig.notifier.unload();
    expect(rig.state.contextUsed, isNull);
  });

  test('the speed counts the answer, and the tokens add up', () async {
    rig = _Rig();
    await rig.ready();
    await ask(
      'Suggest 2 movies',
      searching({}, 'Here you go: Title 11 (2021)'),
    );
    final turn = await lastTurn();
    expect(turn.outputTokens, 30);
    expect(turn.ttftMs, isNotNull);
    expect(turn.tokensEstimated, isFalse);
  });

  test('the tokens of both passes of a fallback are added', () async {
    rig = _Rig();
    await rig.ready();
    final session = rig.runtime.sessions.single;
    session.scripts
      ..add([const FakeText('Alien and Heat')])
      ..add([const FakeText('Real answer')]);
    await rig.notifier.send('Suggest 2 movies');
    final turn = await lastTurn();
    expect(turn.outputTokens, 60);
    expect(turn.inputTokens, 240);
    expect(turn.ttftMs, isNotNull);
  });

  test('one engine chat remembers every message', () async {
    rig = _Rig();
    await rig.ready();
    await ask('What should I watch tonight?', searching());
    await ask('Something shorter', searching());
    final session = rig.runtime.sessions.single;
    expect(session.instructions, hasLength(1));
    expect(session.prompts, [
      'What should I watch tonight?',
      'Something shorter',
    ]);
  });

  test('the kind comes from the message and follow-ups keep it', () async {
    rig = _Rig(
      suggestions: [
        fakeTitle(11),
        fakeTitle(21, type: 'tv'),
      ],
    );
    await rig.ready();
    await ask('Suggest 5 shows', searching({}, 'Title 11 and Title 21'));
    await ask('another one', searching({}, 'Title 11 and Title 21'));
    await ask('show me a movie', searching({}, 'Title 11 and Title 21'));
    await ask('Any good comedy?', searching({}, 'Title 11 and Title 21'));
    final turns = (await rig.records()).single.turns;
    expect(turns.map((t) => t.mediaType), ['tv', 'tv', 'movie', 'movie']);
    expect(rig.titles.asked.map((q) => q.type), ['tv', 'tv', 'movie', 'movie']);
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

  test('both kinds are searched when the kind is open', () async {
    rig = _Rig(
      suggestions: [
        fakeTitle(11),
        fakeTitle(21, type: 'tv'),
      ],
    );
    await rig.ready();
    await ask('Suggest a movie or a show', searching());
    final session = rig.runtime.sessions.single;
    final lines = session.toolResults.single['titles']! as List;
    expect(lines, hasLength(2));
    expect(
      session.toolResults.single['answer_format'],
      contains(askAiPickLine(3)),
    );
    expect(rig.titles.asked.map((q) => q.type).toSet(), {'movie', 'tv'});
  });

  test('titles named in a reply are not offered again', () async {
    rig = _Rig();
    await rig.ready();
    await ask(
      'Suggest 2 movies',
      searching({}, '- **Title 12** (2021) - fine\n- **Title 13** (2021) - ok'),
    );
    await ask('another one', searching());
    final second = rig.runtime.sessions.single.toolResults.last;
    final lines = (second['titles']! as List).join('\n');
    expect(lines, contains('Title 11** (2021)'));
    expect(lines, isNot(contains('Title 12')));
    expect(lines, isNot(contains('Title 13')));
  });

  test('no titles found says so to the model', () async {
    rig = _Rig(suggestions: const []);
    await rig.ready();
    await ask('Suggest 2 movies', searching());
    final result = rig.runtime.sessions.single.toolResults.single;
    expect(result['found'], 0);
    expect(result['note'], contains('Nothing in the catalog'));
    expect(result.containsKey('answer_format'), isFalse);
    expect(
      rig.state.messages.last.actions.single.outcome,
      AiActionOutcome.empty,
    );
  });

  test('taste comes before the titles, labelled as not options', () async {
    rig = _Rig(
      titles: FakeTitles(
        const [],
        suggestions: [fakeTitle(11)],
        liked: [fakeTitle(5, name: 'Heat')],
      ),
    );
    await rig.ready();
    await ask('Suggest a movie', searching());
    final keys = rig.runtime.sessions.single.toolResults.single.keys.toList();
    expect(keys.indexOf('user_taste'), lessThan(keys.indexOf('titles')));
    expect(keys.last, 'answer_format');
    final taste =
        rig.runtime.sessions.single.toolResults.single['user_taste']!
            as Map<String, Object?>;
    expect(taste.keys.single, 'already_watched_and_loved_do_not_suggest');
    expect(taste.values.single, ['Heat']);
  });

  test('the fallback message puts taste before the list', () async {
    rig = _Rig(
      titles: FakeTitles(
        const [],
        suggestions: [fakeTitle(11)],
        liked: [fakeTitle(5, name: 'Heat')],
      ),
    );
    await rig.ready();
    final session = rig.runtime.sessions.single;
    session.scripts
      ..add([const FakeText('Alien')])
      ..add([const FakeText('**Title 11** (2021) - ok')]);
    await rig.notifier.send('Suggest a movie');
    final text = session.prompts.last;
    expect(
      text.indexOf('The user already loved these, do not suggest them: Heat.'),
      isNonNegative,
    );
    expect(
      text.indexOf('do not suggest'),
      lessThan(text.indexOf('Choose only from this list:')),
    );
    expect(text.trimRight(), endsWith(askAiPickLine(5)));
  });

  test('a reply that ignores the list is asked for again, once', () async {
    rig = _Rig(
      titles: FakeTitles(
        const [],
        suggestions: [fakeTitle(11)],
        liked: [fakeTitle(5, name: 'Heat')],
      ),
    );
    await rig.ready();
    final session = rig.runtime.sessions.single;
    session.scripts.add([...searching({}, '- **Heat** (1995) - tense')]);
    session.scripts.add([const FakeText('- **Title 11** (2021) - fine')]);
    await rig.notifier.send('Suggest a movie');
    expect(session.prompts, hasLength(2));
    final again = session.prompts.last;
    expect(again, contains('Choose only from this list:'));
    expect(again, contains('- **Title 11** (2021)'));
    expect(again, isNot(contains('do not suggest')));
    expect(session.forgetCalls, 1);
    expect(session.remembered, [null, 'Suggest a movie']);
    final message = rig.state.messages.last;
    expect(message.text, '- **Title 11** (2021) - fine');
    expect(message.actions.single.note, 'Reply ignored the list, asked again');
    expect((await lastTurn()).prompt, contains('Choose only from this list:'));
  });

  test('a reply that names an offered title is not asked again', () async {
    rig = _Rig();
    await rig.ready();
    await ask('Suggest a movie', searching({}, '- **Title 11** (1999) - ok'));
    expect(rig.runtime.sessions.single.prompts, hasLength(1));
    expect(rig.state.messages.last.actions.single.note, isNull);
  });

  test('a wrong year does not hide a title already suggested', () async {
    rig = _Rig(suggestions: [fakeTitle(11), fakeTitle(12)]);
    await rig.ready();
    await ask('Suggest a movie', searching({}, '**Title 11 (2022)** - ok'));
    await ask('another one', searching({}, 'Title 12 (2021)'));
    final lines =
        (rig.runtime.sessions.single.toolResults.last['titles']! as List).join(
          '\n',
        );
    expect(lines, isNot(contains('Title 11')));
    expect(lines, contains('Title 12'));
  });

  test('a made-up function name stops the loop and the app searches', () async {
    rig = _Rig();
    await rig.ready();
    final session = rig.runtime.sessions.single;
    session.scripts
      ..add([
        for (var i = 0; i < 9; i++) const FakeCall('The Pursuit of Happens'),
      ])
      ..add([const FakeText('**Title 11** (2021) - ok')]);
    await rig.notifier.send('Suggest a movie');
    expect(session.toolResults, hasLength(2));
    expect(session.prompts, hasLength(2));
    expect(session.prompts.last, contains('Choose only from this list:'));
    expect(rig.state.messages.last.text, '**Title 11** (2021) - ok');
    final action = rig.state.messages.last.actions.last;
    expect(action.byApp, isTrue);
    expect(action.note, 'Model did not search');
  });

  test('the count and the offered titles are what the model got', () async {
    rig = _Rig(
      suggestions: [
        for (var i = 1; i <= 30; i++) fakeTitle(i, name: '${'N' * 300} $i'),
      ],
    );
    await rig.ready();
    await ask('Suggest 3 movies', searching({}, '${'N' * 300} 1'));
    final result = rig.runtime.sessions.single.toolResults.single;
    final found = result['found']! as int;
    expect(found, lessThan(30));
    expect(result['titles']! as List, hasLength(found));
    final message = rig.state.messages.last;
    expect(message.actions.single.count, found);
    expect(message.actions.single.titles, hasLength(found));
    expect(message.candidates, hasLength(found));
  });

  test('the arguments the model left out are added and noted', () async {
    rig = _Rig(
      titles: FakeTitles(
        const [],
        suggestions: [fakeTitle(11)],
        people: {'tom hanks'},
      ),
    );
    await rig.ready();
    await ask(
      '3 drama movies with Tom Hanks',
      searching({
        'genres': ['drama'],
        'similar_to': 'Tom Hanks Movies',
        'language': 'chinese',
      }),
    );
    expect(rig.titles.asked.first.person, 'Tom Hanks');
    expect(rig.titles.asked.first.language, isNull);
    final action = rig.state.messages.last.actions.single;
    expect(action.note, 'App added: Tom Hanks');
    expect(action.byApp, isFalse);
    expect(action.args['model'], isA<Map<String, Object?>>());
    expect(action.label, startsWith('Searched:'));
  });

  test(
    'the saved prompt shows the instruction the runtime really sent',
    () async {
      rig = _Rig();
      await rig.ready();
      rig.runtime.sessions.single.instructionSuffix = '\nExample: x';
      await ask('hello', [const FakeText('Hi')]);
      expect(
        (await lastTurn()).prompt,
        startsWith('$askAiInstruction\nExample: x'),
      );
    },
  );

  test('a search with titles but no reply is asked for again', () async {
    rig = _Rig();
    await rig.ready();
    final session = rig.runtime.sessions.single;
    session.scripts
      ..add([const FakeCall(searchToolName), const FakeLimit()])
      ..add([const FakeText('**Title 11** (2021) - ok')]);
    await rig.notifier.send('Suggest a movie');
    expect(session.prompts, hasLength(2));
    expect(session.prompts.last, contains('Choose only from this list:'));
    expect(session.prompts.last, endsWith(askAiPickLine(5)));
    final message = rig.state.messages.last;
    expect(message.text, '**Title 11** (2021) - ok');
    expect(message.actions.single.note, 'Model gave no answer, asked again');
    expect(message.actions.single.byApp, isFalse);
  });

  test('an empty search is not asked for again', () async {
    rig = _Rig(suggestions: const []);
    await rig.ready();
    await ask('Suggest a movie', [
      const FakeCall(searchToolName),
      const FakeLimit(),
    ]);
    expect(rig.runtime.sessions.single.prompts, hasLength(1));
  });

  test('the model decides how long the list is', () async {
    rig = _Rig(suggestions: [for (var i = 1; i <= 20; i++) fakeTitle(i)]);
    await rig.notifier.selectModel('b');
    await rig.ready();
    await ask('Suggest 3 movies', searching());
    final result = rig.runtime.sessions.single.toolResults.single;
    expect(result['found'], 12);
    expect(rig.state.messages.last.actions.single.count, 12);
    expect(result['answer_format'], endsWith(askAiPickLine(3)));
  });

  test(
    'the taste profile and the watched title behind a pick are given',
    () async {
      rig = _Rig(
        titles: FakeTitles(
          const [],
          suggestions: [fakeTitle(11)],
          profile: const TasteProfile(
            movie: KindTaste(
              titles: 12,
              genreIds: [28, 12, 878],
              decades: [2020, 2010],
            ),
          ),
        ),
      );
      await rig.ready();
      await ask('Suggest 3 movies', searching());
      final result = rig.runtime.sessions.single.toolResults.single;
      expect(
        result['user_profile'],
        'The user mostly watches action, adventure and science fiction movies '
        'from the 2010s and 2020s.',
      );
      final keys = result.keys.toList();
      expect(keys.indexOf('user_profile'), lessThan(keys.indexOf('titles')));
    },
  );

  test('the fallback message holds the profile sentence', () async {
    rig = _Rig(
      titles: FakeTitles(
        const [],
        suggestions: [fakeTitle(11)],
        profile: const TasteProfile(
          movie: KindTaste(titles: 12, genreIds: [27], decades: [1980]),
        ),
      ),
    );
    await rig.ready();
    final session = rig.runtime.sessions.single;
    session.scripts
      ..add([const FakeText('x')])
      ..add([const FakeText('**Title 11** (2021) - ok')]);
    await rig.notifier.send('Suggest a movie');
    expect(
      session.prompts.last,
      contains('The user mostly watches horror movies from the 1980s.'),
    );
  });

  test('stop keeps the partial text and the chat usable', () async {
    rig = _Rig();
    await rig.ready();
    final work = rig.notifier.send('Tell me about Heat');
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
    final work = rig.notifier.send('Tell me about Heat');
    await pumpEventQueue();
    rig.runtime.sessions.single.reply!.add('Half');
    await pumpEventQueue();
    rig.runtime.memory = 100;
    await rig.notifier.unload();
    await work;
    expect(rig.runtime.sessions.single.closed, isTrue);
    expect(rig.state.phase, AskAiPhase.idle);
    expect(rig.state.messages.map((m) => m.text), [
      'Tell me about Heat',
      'Half',
    ]);
    final record = (await rig.records()).single;
    expect(record.turns.single.status, TurnStatus.stopped);
    expect(record.turns.single.reply, 'Half');
    expect(record.session.endReason, EndReason.unloaded);
    expect(record.session.memoryAfterUnloadBytes, 100);
  });

  test('a failed reply keeps the partial text and can be retried', () async {
    rig = _Rig();
    await rig.ready();
    final work = rig.notifier.send('Tell me about Heat');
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
    expect(rig.state.messages.map((m) => m.text), ['Tell me about Heat']);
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
    final work = rig.notifier.send('Tell me about Heat');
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
    final work = rig.notifier.send('Tell me about Heat');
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

  test('a suggestion message lists the found titles to choose from', () {
    final text = buildAskAiMessage(
      'Suggest 2 movies',
      kind: AskKind.movie,
      suggestion: true,
      found: const SearchResult(
        lines: ['Heat (1995) | Crime', 'Alien (1979)'],
        pick: 2,
        answerFormat: '',
        liked: ['Se7en'],
        notes: ['Few titles matched.'],
      ),
    );
    expect(
      text,
      'Suggest 2 movies\n\n'
      'The user already loved these, do not suggest them: Se7en.\n'
      'Few titles matched.\n\n'
      'Choose only from this list:\n'
      '- Heat (1995) | Crime\n- Alien (1979)\n\n'
      '${askAiPickLine(2)}',
    );
    expect(buildAskAiMessage('hi', kind: AskKind.any, suggestion: false), 'hi');
    expect(
      buildAskAiMessage('Suggest a movie', kind: 'movie', suggestion: true),
      contains('Only real, well-known titles.'),
    );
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
