import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:movies_app/core/catalog/catalog_install_provider.dart';
import 'package:movies_app/core/catalog/catalog_install_state.dart';
import 'package:movies_app/core/design_system/foundations/app_theme.dart';
import 'package:movies_app/core/device/device_info.dart';
import 'package:movies_app/core/device/network_info.dart';
import 'package:movies_app/core/router/route_paths.dart';
import 'package:movies_app/core/router/routes.dart';
import 'package:movies_app/modules/ask_ai/models/chat_memory.dart';
import 'package:movies_app/modules/ask_ai/models/llm_types.dart';
import 'package:movies_app/modules/ask_ai/repo/llm_runtime.dart';
import 'package:movies_app/modules/detail/providers/title_detail_providers.dart';
import 'package:movies_app/modules/discover/view_models/deck.dart';
import 'package:movies_app/modules/onboarding/providers/onboarding_picks_provider.dart';
import 'package:movies_app/shared/onboarding/view_models/onboarding.dart';
import 'package:movies_app/shared/titles/models/browse_query.dart';
import 'package:movies_app/shared/titles/models/suggestion_query.dart';
import 'package:movies_app/shared/titles/models/taste_profile.dart';
import 'package:movies_app/shared/titles/models/title_match.dart';
import 'package:movies_app/shared/titles/models/title_view.dart';
import 'package:movies_app/shared/titles/repo/title_repository.dart';
import 'package:movies_app/shared/titles/view_models/browse.dart';
import 'package:movies_app/shared/titles/view_models/marks.dart';

TitleView fakeTitle(
  int id, {
  String type = 'movie',
  String? name,
  bool watched = false,
  bool notInterested = false,
  bool favorite = false,
  bool watchlisted = false,
  String? review,
  int? rating,
  String overview = 'A short overview.',
}) => TitleView(
  id: id,
  type: type,
  title: name ?? 'Title $id',
  overview: overview,
  genreIds: const [18],
  originalLanguage: 'en',
  releaseDate: '2021-05-01',
  year: 2021,
  voteAverage: 8.1,
  voteCount: 1200,
  watched: watched,
  notInterested: notInterested,
  favorite: favorite,
  watchlisted: watchlisted,
  review: review,
  rating: rating,
);

TitleView bareTitle() => const TitleView(
  id: 7,
  type: 'movie',
  title: 'Bare',
  overview: '',
  genreIds: [],
  originalLanguage: '',
);

class FakeMarks extends Marks {
  FakeMarks({this.failWith});

  /// When set, every mark throws it.
  final Object? failWith;
  final log = <String>[];
  final restored = <TitleMark>[];

  @override
  List<TitleMark> build() => const [];

  @override
  Future<TitleMark> current(int id, String type) async =>
      TitleMark(id: id, type: type, rating: 3);

  @override
  Future<void> setWatched(int id, String type, bool value) async =>
      failWith != null ? throw failWith! : log.add('watched:$type:$id:$value');

  @override
  Future<void> setRating(int id, String type, int? rating) async =>
      log.add('rating:$type:$id:$rating');

  @override
  Future<void> setNotInterested(int id, String type, bool value) async =>
      log.add('pass:$type:$id:$value');

  @override
  Future<void> setFavorite(int id, String type, bool value) async =>
      log.add('favorite:$type:$id:$value');

  @override
  Future<void> setWatchlisted(int id, String type, bool value) async =>
      failWith != null
      ? throw failWith!
      : log.add('watchlist:$type:$id:$value');

  @override
  Future<void> rateAndReview(
    int id,
    String type, {
    required int? rating,
    required String? review,
  }) async => log.add('review:$type:$id:$rating:$review');

  @override
  Future<void> restore(TitleMark previous) async => restored.add(previous);
}

class FakeOnboarding extends Onboarding {
  FakeOnboarding({this.done = false});

  final bool done;
  static Set<({int id, String type})>? completedWith;
  static bool failNext = false;

  @override
  Future<bool> build() async => done;

  @override
  Future<void> complete(Set<({int id, String type})> picks) async {
    if (failNext) {
      failNext = false;
      throw StateError('disk full');
    }
    completedWith = picks;
    state = const AsyncData(true);
  }

  @override
  Future<void> skip() async => state = const AsyncData(true);

  @override
  Future<void> reset() async => state = const AsyncData(false);
}

class FakeBrowse extends Browse {
  FakeBrowse(this.pages, {this.onLoadMore});

  final FutureOr<BrowsePage> Function(BrowseQuery query) pages;
  final void Function()? onLoadMore;

  @override
  Future<BrowsePage> build(BrowseQuery query) async => pages(query);

  @override
  Future<void> loadMore() async => onLoadMore?.call();
}

class FakeDeck extends Deck {
  FakeDeck(this.titles);

  final List<TitleView> titles;

  @override
  Future<List<TitleView>> build(String type) async => titles;

  @override
  void remove(int id) {}
}

BrowsePage page(List<TitleView> titles) =>
    BrowsePage(titles: titles, hasMore: false);

Future<void> loadFonts() async {
  final loader = FontLoader('PlusJakartaSans');
  for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
    loader.addFont(rootBundle.load('assets/fonts/PlusJakartaSans-$weight.ttf'));
  }
  await loader.load();
}

Widget testApp({
  Widget? home,
  Override? install,
  Override? titleById,
  Override? related,
  bool onboarded = true,
  List<TitleView>? deck,
  FutureOr<BrowsePage> Function(BrowseQuery)? browse,
  Map<String, List<TitleView>>? picks,
  Map<String, List<TitleView>>? recent,
  FakeMarks? marks,
  void Function()? onLoadMore,
  List<Override> extra = const [],
}) {
  final overrides = <Override>[
    ...extra,
    install ??
        catalogInstallProvider.overrideWith(
          (ref) =>
              Stream.value(const CatalogInstallState(progress: 1, ready: true)),
        ),
    onboardingProvider.overrideWith(() => FakeOnboarding(done: onboarded)),
    marksProvider.overrideWith(() => marks ?? FakeMarks()),
    deckProvider.overrideWith2(
      (type) => FakeDeck(deck ?? [fakeTitle(1), fakeTitle(2), fakeTitle(3)]),
    ),
    browseProvider.overrideWith2(
      (query) => FakeBrowse(
        browse ?? (_) => page([fakeTitle(1)]),
        onLoadMore: onLoadMore,
      ),
    ),
    onboardingPicksProvider.overrideWith(
      (ref, type) => (picks ?? const {})[type] ?? <TitleView>[],
    ),
    recentReleasesProvider.overrideWith(
      (ref, type) => (recent ?? const {})[type] ?? <TitleView>[],
    ),
    titleById ??
        titleByIdProvider.overrideWith(
          (ref, arg) => fakeTitle(arg.$1, type: arg.$2),
        ),
    related ??
        relatedTitlesProvider.overrideWith((ref, arg) => <RelatedTitle>[]),
  ];
  if (home != null) {
    overrides.add(
      appRouterProvider.overrideWith((ref) {
        final router = GoRouter(
          routes: [
            GoRoute(
              path: AppRoutePaths.home,
              builder: (context, state) => home,
            ),
            titleRoute(),
          ],
        );
        ref.onDispose(router.dispose);
        return router;
      }),
    );
  }
  return ProviderScope(
    overrides: overrides,
    child: Consumer(
      builder: (context, ref, _) => MaterialApp.router(
        routerConfig: ref.watch(appRouterProvider),
        theme: buildAppTheme(),
        debugShowCheckedModeBanner: false,
        builder: (context, child) => MediaQuery.withClampedTextScaling(
          minScaleFactor: 1,
          maxScaleFactor: 2,
          child: child!,
        ),
      ),
    ),
  );
}

void useSurface(
  WidgetTester tester, {
  Size size = const Size(375, 667),
  double textScale = 1,
}) {
  tester.view.physicalSize = size * 2;
  tester.view.devicePixelRatio = 2;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(() {
    tester.view.reset();
    tester.platformDispatcher.clearAllTestValues();
  });
}

/// One step of a scripted reply.
sealed class FakeStep {
  const FakeStep();
}

class FakeText extends FakeStep {
  const FakeText(this.text);

  final String text;
}

class FakeCall extends FakeStep {
  const FakeCall(this.name, [this.args = const {}]);

  final String name;
  final Map<String, Object?> args;
}

/// Pauses the script until [gate] completes or the reply is stopped.
class FakeWait extends FakeStep {
  const FakeWait(this.gate);

  final Completer<void> gate;
}

/// The call cap was hit.
class FakeLimit extends FakeStep {
  const FakeLimit();
}

class FakeLlmSession implements LlmSession {
  FakeLlmSession({this.backend = AskAiBackend.gpu});

  final AskAiBackend backend;
  final instructions = <String>[];
  final toolLists = <List<LlmTool>>[];
  final prompts = <String>[];
  final remembered = <String?>[];
  final replyKept = <String Function(String)?>[];
  final seeds = <int>[];

  /// What each send rebuilt the chat from, or null when it did not rebuild.
  final rebuilds = <List<ChatExchange>?>[];

  /// What the app answered to each scripted call.
  final toolResults = <Map<String, Object?>>[];

  /// Scripted replies, used in order; with none left the reply is [reply].
  final scripts = <List<FakeStep>>[];
  final memory = ChatMemory();
  var closed = false;

  /// What the runtime adds to the instruction it was given.
  var instructionSuffix = '';
  var stopCalls = 0;
  var endChatCalls = 0;
  var forgetCalls = 0;
  int? contextUsedValue = 800;
  StreamController<String>? reply;
  Object? failWith;
  Object? startChatError;
  var _sending = false;
  Completer<void>? _stopGate;

  @override
  AskAiBackend? get loadedBackend => backend;

  @override
  int get contextTokens => 4096;

  @override
  String get chatInstruction =>
      instructions.isEmpty ? '' : '${instructions.last}$instructionSuffix';

  @override
  int? lastInputTokens = 120;

  @override
  int? lastOutputTokens = 30;

  @override
  Future<void> startChat({
    required String systemInstruction,
    required int randomSeed,
    List<LlmTool> tools = const [],
  }) async {
    if (startChatError != null) throw startChatError!;
    instructions.add(systemInstruction);
    toolLists.add(tools);
    seeds.add(randomSeed);
  }

  @override
  Stream<LlmEvent> send(
    String text, {
    LlmToolHandler? onToolCall,
    bool Function()? giveUp,
    String? remember,
    String Function(String reply)? rememberReply,
  }) {
    prompts.add(text);
    remembered.add(remember);
    replyKept.add(rememberReply);
    rebuilds.add(memory.takeRebuild());
    _sending = true;
    final gate = _stopGate = Completer<void>();
    // Closed when the reply ends.
    // ignore: close_sinks
    final out = StreamController<LlmEvent>();
    final answer = StringBuffer();
    var usedTool = false;
    Future<void> finish() async {
      _sending = false;
      memory.finishSend(
        text: text,
        reply: answer.toString(),
        usedTool: usedTool,
        remember: remember,
        rememberReply: rememberReply,
      );
      if (!out.isClosed) await out.close();
    }

    Future<void> play(List<FakeStep> steps) async {
      for (final step in steps) {
        if (gate.isCompleted) return;
        switch (step) {
          case FakeText(:final text):
            answer.write(text);
            out.add(LlmText(text));
          case FakeLimit():
            out.add(const LlmToolLimit());
          case FakeWait(:final gate):
            await Future.any([gate.future, _stopGate!.future]);
          case FakeCall(:final name, :final args):
            usedTool = true;
            answer.clear();
            out
              ..add(const LlmDiscardText())
              ..add(LlmToolStarted(name, args));
            final result = await onToolCall!(name, args);
            toolResults.add(result);
            out.add(LlmToolFinished(name));
            if (giveUp?.call() ?? false) return;
        }
      }
    }

    if (scripts.isEmpty) {
      // Closed by stop and close.
      // ignore: close_sinks
      final controller = reply = StreamController<String>();
      if (failWith != null) controller.addError(failWith!);
      controller.stream.listen(
        (chunk) {
          answer.write(chunk);
          out.add(LlmText(chunk));
        },
        onError: out.addError,
        onDone: finish,
      );
    } else {
      unawaited(play(scripts.removeAt(0)).whenComplete(finish));
    }
    return out.stream;
  }

  @override
  void forgetLastExchange() {
    forgetCalls++;
    memory.forgetLast();
  }

  @override
  Future<int?> contextUsed() async => contextUsedValue;

  @override
  Future<void> stop() async {
    stopCalls++;
    if (_sending) memory.markRebuild();
    final gate = _stopGate;
    if (gate != null && !gate.isCompleted) gate.complete();
    await reply?.close();
  }

  @override
  Future<void> endChat() async {
    endChatCalls++;
    memory.clear();
  }

  @override
  Future<void> close() async {
    closed = true;
    await reply?.close();
  }
}

class FakeLlmRuntime implements LlmRuntime {
  FakeLlmRuntime({
    this.installed = true,
    this.backend = AskAiBackend.gpu,
    this.loadedBackend,
  });

  bool installed;
  AskAiBackend backend;
  AskAiBackend? loadedBackend;
  var readyCalls = 0;
  var loadCalls = 0;
  var memory = 900;
  final sessions = <FakeLlmSession>[];
  final installProgress = <int>[];
  Completer<void>? installGate;
  Completer<void>? loadGate;
  Object? installError;
  Object? loadError;
  Object? uninstallError;

  /// Per-model installs; when null every model follows [installed].
  Set<String>? installedModels;
  final uninstalled = <String>[];
  final installCalls = <String>[];
  Completer<void>? uninstallGate;
  Completer<void>? _cancelled;

  @override
  final models = const [
    LlmModelInfo(
      id: 'a',
      name: 'Alpha',
      sizeBytes: 300 << 20,
      file: 'a.bin',
      readsTaste: true,
    ),
    LlmModelInfo(
      id: 'b',
      name: 'Beta',
      sizeBytes: 900 << 20,
      file: 'b.bin',
      titleLimit: 12,
    ),
    LlmModelInfo(
      id: 'c',
      name: 'Gemma 4 E2B Instruct Extended Edition',
      sizeBytes: 500 << 20,
      file: 'c.bin',
    ),
  ];

  /// What backendsFor answers for every model.
  var backends = const [AskAiBackend.cpu, AskAiBackend.gpu];

  /// Overrides [backends] for single models.
  var backendsByModel = const <String, List<AskAiBackend>>{};

  @override
  List<AskAiBackend> backendsFor(String modelId, {int? ramGb}) =>
      backendsByModel[modelId] ?? backends;

  @override
  AskAiBackend defaultBackendFor(String modelId, {int? ramGb}) {
    final list = backendsFor(modelId, ramGb: ramGb);
    return list.contains(backend) ? backend : list.first;
  }

  @override
  String get platform => 'android';

  @override
  String get osVersion => 'Test 1';

  @override
  int get maxOutputTokens => 512;

  @override
  Future<void> ensureReady() async => readyCalls++;

  @override
  Future<bool> isInstalled(String modelId) async =>
      installedModels?.contains(modelId) ?? installed;

  @override
  Future<void> uninstall(String modelId) async {
    await uninstallGate?.future;
    if (uninstallError != null) throw uninstallError!;
    uninstalled.add(modelId);
    installedModels = {
      for (final m in models)
        if (await isInstalled(m.id) && m.id != modelId) m.id,
    };
  }

  @override
  Future<void> install(
    String modelId,
    void Function(int percent) onProgress,
  ) async {
    installCalls.add(modelId);
    final cancelled = _cancelled = Completer<void>();
    if (installError != null) throw installError!;
    installProgress.forEach(onProgress);
    final gate = installGate;
    if (gate != null) {
      await Future.any([gate.future, cancelled.future]);
      if (cancelled.isCompleted) throw const LlmDownloadCancelled();
    }
    installed = true;
  }

  @override
  void cancelInstall() {
    final cancelled = _cancelled;
    if (cancelled != null && !cancelled.isCompleted) cancelled.complete();
  }

  @override
  Future<LlmSession> load(String modelId, AskAiBackend requested) async {
    loadCalls++;
    await loadGate?.future;
    if (loadError != null) throw loadError!;
    final session = FakeLlmSession(backend: loadedBackend ?? requested);
    sessions.add(session);
    return session;
  }

  @override
  Future<int?> memoryFootprint() async => memory;
}

class FakeDeviceInfo implements DeviceInfo {
  FakeDeviceInfo({this.ramBytes, this.freeBytes});

  int? ramBytes;
  int? freeBytes;
  Object? ramError;
  var ramReads = 0;

  @override
  Future<int?> totalRamBytes() async {
    ramReads++;
    if (ramError != null) throw ramError!;
    return ramBytes;
  }

  @override
  Future<int?> freeStorageBytes() async => freeBytes;
}

class FakeNetworkInfo implements NetworkInfo {
  FakeNetworkInfo({this.wifi = true});

  bool wifi;
  final _changes = StreamController<bool>.broadcast();

  bool get hasListener => _changes.hasListener;

  void change(bool value) {
    if (value == wifi) return;
    wifi = value;
    _changes.add(value);
  }

  @override
  Future<bool> onWifi() async => wifi;

  @override
  Stream<bool> get wifiChanges => _changes.stream;
}

class FakeTitles implements TitleRepository {
  FakeTitles(
    this.watched, {
    this.catalog = const {},
    this.suggestions = const [],
    this.people = const {},
    this.liked = const [],
    this.reviewed = const [],
    this.failSearch = false,
    this.profile = TasteProfile.empty,
  });

  final TasteProfile profile;

  final List<TitleView> liked;
  final List<TitleView> reviewed;

  /// Makes every search throw.
  bool failSearch;

  /// Holds every search until it completes.
  Completer<void>? searchGate;

  /// Lower-case names [hasPerson] knows.
  final Set<String> people;

  /// What [suggestionCandidates] draws from, per kind.
  final List<TitleView> suggestions;
  final asked = <SuggestionQuery>[];

  final List<TitleView> watched;

  /// Catalog titles by their name as the model wrote it.
  final Map<String, TitleView> catalog;
  BrowseQuery? lastQuery;
  var matchCalls = 0;

  @override
  Future<Map<String, TitleView>> matchTitles(
    List<TitleMatchQuery> queries, {
    String? preferType,
    bool mostVoted = false,
  }) async {
    matchCalls++;
    return {for (final q in queries) q.key: ?catalog[q.title]};
  }

  @override
  Future<List<TitleView>> suggestionCandidates(
    SuggestionQuery query, {
    int limit = 120,
  }) async {
    asked.add(query);
    await searchGate?.future;
    if (failSearch) throw StateError('catalog down');
    return [
      for (final t in suggestions)
        if (t.type == query.type && !query.exclude.contains(t.id)) t,
    ];
  }

  @override
  Future<TasteProfile> tasteProfile() async => profile;

  @override
  Future<List<TitleView>> likedTitles({int limit = 10}) async {
    likedCalls++;
    return liked;
  }

  var likedCalls = 0;

  @override
  Future<List<TitleView>> reviewedTitles({int limit = 3}) async => reviewed;

  @override
  Future<TitleView?> find(int id, String type) async {
    for (final t in [...suggestions, ...catalog.values]) {
      if (t.id == id && t.type == type) return t;
    }
    return null;
  }

  @override
  Future<Map<int, String>> becauseFor(
    String type,
    Iterable<int> ids, {
    Set<int> genres = const {},
  }) async => const {};

  @override
  Future<bool> hasPerson(String name) async =>
      people.contains(name.toLowerCase());

  @override
  Future<List<TitleView>> findMany(List<({int id, String type})> refs) async =>
      [
        for (final r in refs)
          for (final t in [...suggestions, ...catalog.values])
            if (t.id == r.id && t.type == r.type) t,
      ];

  @override
  Future<List<TitleView>> browse(
    BrowseQuery query, {
    int limit = 60,
    int offset = 0,
  }) async {
    lastQuery = query;
    return [
      for (final title in watched)
        if (title.type == query.type) title,
    ];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
