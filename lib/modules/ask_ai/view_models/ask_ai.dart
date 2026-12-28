import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/database/ai_sessions_database.dart';
import '../../../core/device/device_info.dart';
import '../../../core/device/device_info_provider.dart';
import '../../../core/device/network_info_provider.dart';
import '../../../shared/titles/models/title_view.dart';
import '../../../shared/titles/providers/title_repository_provider.dart';
import '../models/ask_ai_prompt.dart';
import '../models/ask_ai_state.dart';
import '../models/ask_filters.dart';
import '../models/candidate_match.dart';
import '../models/chat_message.dart';
import '../models/llm_types.dart';
import '../models/model_fit.dart';
import '../models/reply_parts.dart';
import '../models/reply_stats.dart';
import '../models/session_stats.dart';
import '../models/session_uid.dart';
import '../models/suggestion_request.dart';
import '../models/title_ref.dart';
import '../providers/ai_session_providers.dart';
import '../providers/llm_runtime_provider.dart';
import '../repo/ai_session_repository.dart';
import '../repo/candidate_finder.dart';
import '../repo/llm_runtime.dart';
import '../repo/model_installer.dart';
import 'ask_ai_live.dart';

part '../../../generated/modules/ask_ai/view_models/ask_ai.g.dart';

const _memorySampleEvery = Duration(seconds: 1);
const _rateEvery = Duration(milliseconds: 300);

typedef _Template = ({
  LlmModelInfo info,
  AskAiBackend backend,
  AskAiBackend? active,
  int contextTokens,
});

@riverpod
class AskAi extends _$AskAi {
  late LlmRuntime _runtime;
  late ModelInstaller _installer;
  late DeviceInfo _device;
  // Set once the user picks or loads a model; the phone's size then stops choosing.
  var _picked = false;
  var _ramRead = false;
  // Set only by the user's own backend choice; a model change never sets it.
  AskAiBackend? _chosenBackend;
  LlmSession? _session;
  AiSessionRepository? _repo;
  // Bumped by every unload and cancel; work that started earlier is stale.
  var _epoch = 0;
  // Bumped when a different chat takes over; its messages are not touched.
  var _chatSerial = 0;
  var _stopped = false;
  Future<void>? _loadWork;
  Future<void>? _replyWork;
  Future<int?>? _sessionRow;
  _Template? _template;
  // Cancelled by stop, unload and release.
  // ignore: cancel_subscriptions
  StreamSubscription<String>? _subscription;
  Completer<void>? _replyDone;
  var _chatStarted = false;
  var _chatSeed = 0;
  String? _lastKind;
  var _afterSuggestion = false;
  var _filters = AskFilters.none;
  // Titles the replies of this chat already named, so they are not offered again.
  final _suggested = <TitleKey>{};

  @override
  AskAiState build() {
    _runtime = ref.read(llmRuntimeProvider);
    _device = ref.read(deviceInfoProvider);
    _installer = ModelInstaller(_runtime, ref.read(networkInfoProvider));
    ref
      ..listen(askAiReplyProvider, (_, _) {})
      ..listen(askAiRateProvider, (_, _) {})
      ..onDispose(_release);
    final modelId = recommendedModelId(_runtime.models, null);
    return AskAiState(
      modelId: modelId,
      backend: _runtime.defaultBackendFor(modelId),
      availableBackends: _runtime.backendsFor(modelId),
    );
  }

  void _release() {
    _epoch++;
    _installer.cancel();
    final session = _session;
    _session = null;
    unawaited(_haltReply());
    if (session != null) unawaited(_stopAndClose(session));
    unawaited(_endSession(EndReason.unloaded));
  }

  Future<void> _stopAndClose(LlmSession session) async {
    try {
      await session.stop();
    } catch (_) {
      // Closing below releases the model whether or not the stop worked.
    }
    await _closeQuietly(session);
  }

  Future<void> _closeQuietly(LlmSession session) async {
    try {
      await session.close();
    } catch (_) {
      // Nothing left to release if closing fails; the unload still completes.
    }
  }

  bool _current(int epoch) => ref.mounted && epoch == _epoch;

  Future<AiSessionRepository> _repository() async {
    final cached = _repo;
    if (cached != null) return cached;
    final repo = await ref.read(aiSessionRepositoryProvider.future);
    return _repo = repo;
  }

  // A storage error must never break the model, so it is only logged.
  Future<void> _save(
    Future<void> Function(AiSessionRepository repo) write,
  ) async {
    try {
      final repo = await _repository();
      await write(repo);
    } catch (error) {
      debugPrint('Ask AI storage failed: $error');
    }
  }

  AskAiBackend _backendFor(String modelId, {AskAiBackend? exact}) {
    final available = _runtime.backendsFor(modelId, ramGb: state.ramGb);
    for (final wanted in [exact, _chosenBackend]) {
      if (wanted != null && available.contains(wanted)) return wanted;
    }
    return _runtime.defaultBackendFor(modelId, ramGb: state.ramGb);
  }

  /// The state with [modelId] chosen and a backend that model can run on.
  AskAiState _choice(String modelId, {AskAiBackend? exact}) => state.copyWith(
    modelId: modelId,
    backend: _backendFor(modelId, exact: exact),
    availableBackends: _runtime.backendsFor(modelId, ramGb: state.ramGb),
  );

  Future<void> selectModel(String modelId) async {
    if (state.busy || modelId == state.modelId) return;
    if (state.loaded) await unload(EndReason.switched);
    if (!ref.mounted || state.busy) return;
    _picked = true;
    state = _choice(modelId).copyWith(notice: null);
  }

  Future<void> selectBackend(AskAiBackend backend) async {
    if (state.busy || backend == state.backend) return;
    if (!state.availableBackends.contains(backend)) return;
    if (state.loaded) await unload(EndReason.switched);
    if (!ref.mounted || state.busy) return;
    _chosenBackend = backend;
    state = state.copyWith(backend: backend, notice: null);
  }

  /// From the chat: stop any reply, unload, load the choice and open a new chat.
  Future<void> switchTo({String? modelId, AskAiBackend? backend}) async {
    if (state.deleting) return;
    final model = modelId ?? state.modelId;
    final next = backend != null || modelId != null
        ? _backendFor(model, exact: backend)
        : state.backend;
    if (model == state.modelId && next == state.backend) return;
    if (state.phase == AskAiPhase.generating) {
      await stop();
      await _replyWork;
    }
    if (!ref.mounted || state.busy) return;
    final previousModel = state.previousModelId ?? state.modelId;
    final previousBackend = state.previousBackend ?? state.backend;
    if (state.loaded) await unload(EndReason.switched);
    if (!ref.mounted || state.busy) return;
    _picked = true;
    if (backend != null && _backendFor(model, exact: backend) == backend) {
      _chosenBackend = backend;
    }
    state = _choice(model, exact: backend).copyWith(
      notice: null,
      previousModelId: previousModel,
      previousBackend: previousBackend,
    );
    await initialize();
  }

  /// Loads the model that was open before a switch failed or was cancelled.
  Future<void> restorePrevious() async {
    final model = state.previousModelId;
    if (!state.canInitialize || model == null) return;
    state = _choice(model, exact: state.previousBackend).copyWith(notice: null);
    await initialize();
  }

  Future<void> initialize() {
    if (!state.canInitialize) return _loadWork ?? Future.value();
    return _loadWork = _initialize(++_epoch);
  }

  Future<void> _initialize(int epoch) async {
    final modelId = state.modelId;
    final backend = state.backend;
    _picked = true;
    var downloading = false;
    state = state.copyWith(
      phase: AskAiPhase.preparing,
      notice: null,
      waitingForWifi: false,
      downloadPercent: 0,
      loadedBackend: null,
      memoryAfterLoad: null,
    );
    LlmSession? loaded;
    try {
      await _runtime.ensureReady();
      if (!_current(epoch)) return;
      await _refreshDownloaded();
      if (!_current(epoch)) return;
      final info = _runtime.models.firstWhere((m) => m.id == modelId);
      final installed = await _runtime.isInstalled(modelId);
      if (!_current(epoch)) return;
      if (!installed) {
        final free = await _readFreeBytes();
        if (!_current(epoch)) return;
        state = state.copyWith(freeBytes: free);
        if (storageShortfall(info, free) > 0) {
          state = state.copyWith(
            phase: AskAiPhase.idle,
            notice: AskAiNotice.lowStorage,
          );
          return;
        }
      }
      final before = await _runtime.memoryFootprint();
      if (!_current(epoch)) return;
      _sessionRow = _insertSession(info, backend, memoryBefore: before);
      final downloadClock = Stopwatch();
      if (!installed) {
        downloading = true;
        state = state.copyWith(phase: AskAiPhase.downloading);
        downloadClock.start();
      }
      await _installer.install(
        modelId,
        onProgress: (percent) {
          if (_current(epoch)) state = state.copyWith(downloadPercent: percent);
        },
        onWaitingForWifi: (waiting) {
          if (_current(epoch)) state = state.copyWith(waitingForWifi: waiting);
        },
      );
      if (!_current(epoch)) return;
      state = state.copyWith(
        phase: AskAiPhase.loading,
        waitingForWifi: false,
        downloaded: {...state.downloaded, modelId},
      );
      final loadClock = Stopwatch()..start();
      loaded = await _runtime.load(modelId, backend);
      // An unload that arrived during the load has already reset the state.
      if (!_current(epoch)) return;
      final memory = await _runtime.memoryFootprint();
      if (!_current(epoch)) return;
      final row = await _sessionRow;
      if (!_current(epoch)) return;
      _session = loaded;
      loaded = null;
      final active = _session!.loadedBackend;
      _template = (
        info: info,
        backend: backend,
        active: active,
        contextTokens: _session!.contextTokens,
      );
      _resetChat();
      state = state.copyWith(
        phase: AskAiPhase.ready,
        loadedBackend: active,
        memoryAfterLoad: memory,
        messages: const [],
        chatFull: false,
        sessionId: row,
        previousModelId: null,
        previousBackend: null,
      );
      unawaited(HapticFeedback.lightImpact());
      await _patchSession(
        AiSessionsCompanion(
          activeBackend: Value(active?.name),
          contextTokens: Value(_session!.contextTokens),
          downloadMs: Value(
            installed ? null : downloadClock.elapsedMilliseconds,
          ),
          loadMs: Value(loadClock.elapsedMilliseconds),
          memoryLoadedBytes: Value(memory),
        ),
      );
    } on LlmDownloadCancelled {
      if (_current(epoch)) {
        state = state.copyWith(phase: AskAiPhase.idle, waitingForWifi: false);
        await _endSession(EndReason.unloaded);
      }
    } on LlmException catch (error) {
      await _failLoad(
        epoch,
        error is LlmDownloadFailed
            ? AskAiNotice.downloadFailed
            : AskAiNotice.loadFailed,
        error.cause ?? error,
      );
    } catch (error) {
      await _failLoad(epoch, AskAiNotice.loadFailed, error);
    } finally {
      // A model that finished loading after it went stale is never kept.
      if (loaded != null) await _closeQuietly(loaded);
      if (downloading) unawaited(refreshStorage());
    }
  }

  void _resetChat() {
    _chatSerial++;
    _chatStarted = false;
    _lastKind = null;
    _afterSuggestion = false;
    _filters = AskFilters.none;
    _suggested.clear();
    if (ref.mounted) {
      ref.read(askAiReplyProvider.notifier).write('');
      ref.read(askAiRateProvider.notifier).write(null);
    }
  }

  /// Reads the phone's size, free space and downloaded models, and preselects.
  Future<void> refreshDownloaded() async {
    if (!state.canInitialize) return;
    try {
      await _runtime.ensureReady();
      if (ref.mounted && state.canInitialize) await _refreshDownloaded();
    } catch (error) {
      debugPrint('Ask AI could not read the downloaded models: $error');
    }
    await (_readRam(), refreshStorage()).wait;
    if (!ref.mounted || !state.canInitialize || _picked) return;
    final id = preselectedModelId(
      _runtime.models,
      state.downloaded,
      state.ramGb,
    );
    if (id != state.modelId) state = _choice(id);
  }

  Future<void> _readRam() async {
    if (_ramRead) return;
    _ramRead = true;
    try {
      final ram = ramGb(await _device.totalRamBytes());
      if (!ref.mounted) return;
      state = state.copyWith(ramGb: ram);
      state = _choice(state.modelId);
    } catch (error) {
      debugPrint('Ask AI could not read the memory size: $error');
    }
  }

  Future<int?> _readFreeBytes() async {
    try {
      return await _device.freeStorageBytes();
    } catch (error) {
      debugPrint('Ask AI could not read the free space: $error');
      return null;
    }
  }

  /// Re-reads the free space; the page calls it when the app comes back.
  Future<void> refreshStorage() async {
    final free = await _readFreeBytes();
    if (ref.mounted) state = state.copyWith(freeBytes: free);
  }

  /// Deletes a downloaded model file; chats and sessions stay.
  Future<void> deleteModel(String modelId) async {
    if (state.busy) return;
    state = state.copyWith(deleting: true);
    try {
      if (state.loaded && state.modelId == modelId) {
        await unload(EndReason.switched);
        if (!ref.mounted) return;
      }
      var failed = false;
      try {
        await _runtime.ensureReady();
        await _runtime.uninstall(modelId);
      } catch (error) {
        failed = true;
        debugPrint('Ask AI could not delete $modelId: $error');
      }
      if (!ref.mounted) return;
      final stale =
          state.notice == AskAiNotice.deleteFailed ||
          state.notice == AskAiNotice.lowStorage;
      state = state.copyWith(
        notice: failed
            ? AskAiNotice.deleteFailed
            : (stale ? null : state.notice),
      );
      try {
        await _refreshDownloaded();
      } catch (error) {
        debugPrint('Ask AI could not read the downloaded models: $error');
      }
      await refreshStorage();
    } finally {
      if (ref.mounted) state = state.copyWith(deleting: false);
    }
  }

  Future<void> _refreshDownloaded() async {
    final models = _runtime.models;
    final installed = await Future.wait([
      for (final m in models) _runtime.isInstalled(m.id),
    ]);
    final found = {
      for (var i = 0; i < models.length; i++)
        if (installed[i]) models[i].id,
    };
    if (ref.mounted) state = state.copyWith(downloaded: found);
  }

  Future<void> _failLoad(int epoch, AskAiNotice notice, Object error) async {
    if (!_current(epoch)) return;
    state = state.copyWith(
      phase: AskAiPhase.idle,
      waitingForWifi: false,
      notice: notice,
    );
    unawaited(HapticFeedback.heavyImpact());
    await _endSession(EndReason.loadFailed, error: error.toString());
  }

  Future<int?> _insertSession(
    LlmModelInfo info,
    AskAiBackend backend, {
    int? memoryBefore,
    AskAiBackend? active,
    int contextTokens = 0,
  }) async {
    int? id;
    await _save((repo) async {
      id = await repo.startSession(
        AiSessionsCompanion.insert(
          uid: newSessionUid(),
          startedAt: DateTime.now(),
          modelId: info.id,
          modelFile: info.file,
          modelSizeBytes: info.sizeBytes,
          requestedBackend: backend.name,
          activeBackend: Value(active?.name),
          contextTokens: Value(contextTokens),
          platform: _runtime.platform,
          osVersion: _runtime.osVersion,
          memoryBeforeBytes: Value(memoryBefore),
        ),
      );
    });
    return id;
  }

  Future<void> _patchSession(AiSessionsCompanion changes) async {
    final id = await _sessionRow;
    if (id == null) return;
    await _save((repo) => repo.updateSession(id, changes));
  }

  Future<void> _endSession(
    String reason, {
    int? memoryAfterUnload,
    String? error,
  }) async {
    final row = _sessionRow;
    _sessionRow = null;
    final id = await row;
    if (id == null) return;
    await _save(
      (repo) => repo.updateSession(
        id,
        AiSessionsCompanion(
          endedAt: Value(DateTime.now()),
          endReason: Value(reason),
          memoryAfterUnloadBytes: Value(memoryAfterUnload),
          error: Value(error),
        ),
      ),
    );
  }

  /// Ends a chat's row; one with no messages and no load stats is dropped.
  Future<void> _closeChatRow(Future<int?>? row) async {
    final id = await row;
    if (id == null) return;
    await _save((repo) async {
      final record = await repo.session(id);
      final empty =
          record != null &&
          record.turns.isEmpty &&
          record.session.loadMs == null &&
          record.session.downloadMs == null;
      if (empty) {
        await repo.deleteSession(id);
        return;
      }
      await repo.updateSession(
        id,
        AiSessionsCompanion(
          endedAt: Value(DateTime.now()),
          endReason: const Value(EndReason.newChat),
        ),
      );
    });
  }

  void cancelDownload() {
    if (state.phase != AskAiPhase.downloading) return;
    _installer.cancel();
  }

  Future<void> cancelLoad() async {
    if (state.phase == AskAiPhase.downloading) {
      cancelDownload();
      return;
    }
    await unload();
  }

  Future<void> _haltReply() async {
    final subscription = _subscription;
    _subscription = null;
    await subscription?.cancel();
    final done = _replyDone;
    if (done != null && !done.isCompleted) done.complete();
  }

  Future<void> stop() async {
    if (!state.canStop) return;
    _stopped = true;
    await _session?.stop();
    await _haltReply();
  }

  /// Stops any work and closes the model; the messages stay readable.
  Future<void> unload([String reason = EndReason.unloaded]) async {
    if (!state.canUnload) return;
    _epoch++;
    final hadModel = _session != null || state.phase == AskAiPhase.loading;
    state = state.copyWith(phase: AskAiPhase.unloading);
    _installer.cancel();
    final session = _session;
    _session = null;
    _template = null;
    _chatStarted = false;
    int? memory;
    try {
      await session?.stop();
      await _haltReply();
      await _replyWork;
      await _loadWork;
      if (session != null) await _closeQuietly(session);
      memory = hadModel ? await _runtime.memoryFootprint() : null;
      await _endSession(reason, memoryAfterUnload: memory);
      if (!ref.mounted) return;
      state = state.copyWith(
        phase: AskAiPhase.idle,
        loadedBackend: null,
        waitingForWifi: false,
      );
    } finally {
      if (ref.mounted && state.phase == AskAiPhase.unloading) {
        state = state.copyWith(
          phase: AskAiPhase.idle,
          loadedBackend: null,
          waitingForWifi: false,
        );
      }
    }
  }

  /// The app went to the background: free the memory, keep a running download.
  Future<void> onBackground() async {
    if (state.phase == AskAiPhase.downloading) return;
    await unload(EndReason.backgrounded);
  }

  /// Starts a fresh chat on the loaded model without reloading it.
  Future<void> newChat() async {
    if (state.phase == AskAiPhase.generating) {
      await stop();
      await _replyWork;
    }
    final template = _template;
    final session = _session;
    if (state.phase != AskAiPhase.ready || template == null) return;
    final epoch = _epoch;
    final oldRow = _sessionRow;
    _sessionRow = _insertSession(
      template.info,
      template.backend,
      active: template.active,
      contextTokens: template.contextTokens,
    );
    _resetChat();
    state = state.copyWith(
      messages: const [],
      chatFull: false,
      sessionId: null,
    );
    try {
      await session?.endChat();
    } catch (_) {
      // The next chat opens its own; a leftover one is closed with the model.
    }
    await _closeChatRow(oldRow);
    final id = await _sessionRow;
    if (_current(epoch)) state = state.copyWith(sessionId: id);
  }

  Future<void> send(String text) {
    final request = text.trim();
    if (request.isEmpty || !state.canSend) return _replyWork ?? Future.value();
    return _replyWork = _send(request, _epoch);
  }

  /// Sends the last request again after a failed reply.
  Future<void> retry() {
    final messages = state.messages;
    if (messages.length < 2 ||
        messages.last.fromUser ||
        messages.last.ending != MessageEnding.failed) {
      return _replyWork ?? Future.value();
    }
    final request = messages[messages.length - 2].text;
    state = state.copyWith(messages: messages.sublist(0, messages.length - 2));
    return send(request);
  }

  /// The titles offered for [request]; none when the library cannot be read.
  Future<List<TitleView>> _offer(String request, String kind) async {
    try {
      final repo = await ref.read(titleRepositoryProvider.future);
      final asked = parseAskFilters(request);
      _filters = _afterSuggestion && isFollowUpRequest(request)
          ? asked.over(_filters)
          : asked;
      return await CandidateFinder(repo).find(
        kind: kind,
        filters: _filters,
        suggested: _suggested,
        seed: _chatSeed + state.messages.length,
      );
    } catch (error) {
      debugPrint('Ask AI could not pick titles to offer: $error');
      return const <TitleView>[];
    }
  }

  Future<List<TitleRef>> _offerRefs(String request, String kind) async => [
    for (final t in await _offer(request, kind))
      TitleRef(id: t.id, type: t.type, title: t.title, year: t.year),
  ];

  void _noteSuggested(String reply, List<TitleRef> offered) {
    for (final part in splitReply(reply)) {
      if (part is! ReplyEntry) continue;
      final match = mapToCandidate(part.title, offered);
      if (match != null) _suggested.add((id: match.id, type: match.type));
    }
  }

  Future<void> _send(String request, int epoch) async {
    final session = _session;
    if (session == null) return;
    final serial = _chatSerial;
    _stopped = false;
    final live = ref.read(askAiReplyProvider.notifier)..write('');
    final rate = ref.read(askAiRateProvider.notifier);
    final detected = askKindOf(request);
    final kind = detected == AskKind.any ? _lastKind ?? AskKind.any : detected;
    _lastKind = kind;
    state = state.copyWith(
      phase: AskAiPhase.generating,
      messages: [
        ...state.messages,
        ChatMessage(
          id: state.messages.length,
          fromUser: true,
          text: request,
          kind: kind,
        ),
      ],
    );
    final clock = Stopwatch();
    final reply = StringBuffer();
    Duration? firstToken;
    Duration? lastRate;
    var chunks = 0;
    int? peak;
    int? turnId;
    var flushed = 0;
    var status = TurnStatus.stopped;
    String? failure;
    Timer? sampler;
    var offered = const <TitleRef>[];
    try {
      final first = !_chatStarted;
      if (first) {
        _chatSeed = Random().nextInt(1 << 31);
        await session.startChat(
          systemInstruction: askAiInstruction,
          randomSeed: _chatSeed,
        );
        _chatStarted = true;
        if (!_current(epoch) || _stopped) return;
      }
      final suggestion = isSuggestionRequest(
        request,
        afterSuggestion: _afterSuggestion,
      );
      if (suggestion) {
        offered = await _offerRefs(request, kind);
        if (!_current(epoch) || _stopped) return;
        _setOffered(offered);
      }
      _afterSuggestion = suggestion;
      final message = buildAskAiMessage(
        request,
        kind: kind,
        suggestion: suggestion,
        candidates: offered,
      );
      turnId = await _insertTurn(
        request: request,
        prompt: first ? '$askAiInstruction\n\n$message' : message,
        kind: kind,
        titles: [for (final c in offered) c.toJson()],
      );
      if (!_current(epoch) || _stopped) return;
      Future<void> sample() async {
        final bytes = await _runtime.memoryFootprint();
        if (bytes != null && (peak == null || bytes > peak!)) peak = bytes;
      }

      await sample();
      final row = turnId;
      sampler = Timer.periodic(_memorySampleEvery, (_) {
        unawaited(sample());
        // Keeps the partial reply if the app is killed mid-reply.
        if (row != null && reply.length != flushed) {
          flushed = reply.length;
          final text = reply.toString();
          unawaited(
            _save(
              (repo) =>
                  repo.updateTurn(row, AiTurnsCompanion(reply: Value(text))),
            ),
          );
        }
      });
      clock.start();
      final done = _replyDone = Completer<void>();
      _subscription = session
          .send(
            message,
            remember: suggestion ? request : null,
            rememberReply: suggestion ? suggestionSummary : null,
          )
          .listen(
            (chunk) {
              chunks++;
              firstToken ??= clock.elapsed;
              reply.write(chunk);
              if (!_current(epoch)) return;
              live.write(reply.toString());
              final now = clock.elapsed;
              if (lastRate != null && now - lastRate! < _rateEvery) return;
              final speed = ReplyStats.decodeRate(
                tokens: chunks,
                decode: now - firstToken!,
              );
              if (speed == null) return;
              lastRate = now;
              rate.write(RateReading(speed, approximate: true));
            },
            onError: (Object error) {
              if (!done.isCompleted) done.completeError(error);
            },
            onDone: () {
              if (!done.isCompleted) done.complete();
            },
            cancelOnError: true,
          );
      await done.future;
      status = _stopped || !_current(epoch)
          ? TurnStatus.stopped
          : TurnStatus.complete;
    } on LlmContextLimit catch (error) {
      status = TurnStatus.contextLimit;
      failure = '${error.cause ?? error}';
      if (_current(epoch)) unawaited(HapticFeedback.heavyImpact());
    } catch (error) {
      status = TurnStatus.failed;
      failure = error is LlmException ? '${error.cause ?? error}' : '$error';
      if (_current(epoch)) unawaited(HapticFeedback.heavyImpact());
    } finally {
      sampler?.cancel();
      if (chunks > 0) _noteSuggested(reply.toString(), offered);
      _subscription = null;
      _replyDone = null;
      final stats = chunks == 0
          ? null
          : ReplyStats.measure(
              timeToFirstToken: firstToken,
              total: clock.elapsed,
              chunks: chunks,
              reportedTokens: session.lastOutputTokens,
            );
      if (turnId != null) {
        await _finishTurn(
          turnId,
          status: status,
          error: failure,
          reply: reply.toString(),
          stats: stats,
          inputTokens: session.lastInputTokens,
          duration: clock.elapsed,
          peak: peak,
        );
      }
      _showReply(
        serial: serial,
        epoch: epoch,
        status: status,
        text: reply.toString(),
        kind: kind,
        offered: offered,
        stats: stats,
        rate: rate,
        live: live,
      );
    }
  }

  void _showReply({
    required int serial,
    required int epoch,
    required String status,
    required String text,
    required String kind,
    required List<TitleRef> offered,
    required ReplyStats? stats,
    required AskAiRate rate,
    required AskAiReply live,
  }) {
    if (ref.mounted && serial == _chatSerial) {
      final speed = stats?.tokensPerSecond;
      if (speed != null) {
        rate.write(RateReading(speed, approximate: stats!.estimated));
      }
      final silent = status == TurnStatus.complete && text.isEmpty;
      state = state.copyWith(
        phase: _current(epoch) && state.phase == AskAiPhase.generating
            ? AskAiPhase.ready
            : state.phase,
        chatFull: state.chatFull || status == TurnStatus.contextLimit,
        messages: [
          ...state.messages,
          ChatMessage(
            id: state.messages.length,
            fromUser: false,
            text: text,
            kind: kind,
            candidates: offered,
            ending: silent ? MessageEnding.failed : _ending(status),
            note: silent ? 'The model did not reply.' : null,
          ),
        ],
      );
      live.write('');
      if (status == TurnStatus.complete && text.isNotEmpty) {
        unawaited(HapticFeedback.lightImpact());
      }
    } else if (_current(epoch) && state.phase == AskAiPhase.generating) {
      state = state.copyWith(phase: AskAiPhase.ready);
    }
  }

  MessageEnding _ending(String status) => switch (status) {
    TurnStatus.complete => MessageEnding.complete,
    TurnStatus.contextLimit => MessageEnding.full,
    TurnStatus.failed => MessageEnding.failed,
    _ => MessageEnding.stopped,
  };

  void _setOffered(List<TitleRef> offered) {
    final messages = state.messages;
    if (messages.isEmpty) return;
    final last = messages.last;
    state = state.copyWith(
      messages: [
        ...messages.take(messages.length - 1),
        ChatMessage(
          id: last.id,
          fromUser: last.fromUser,
          text: last.text,
          kind: last.kind,
          candidates: offered,
        ),
      ],
    );
  }

  Future<int?> _insertTurn({
    required String request,
    required String prompt,
    required String kind,
    required List<Map<String, Object?>> titles,
  }) async {
    final sessionId = await _sessionRow;
    if (sessionId == null) return null;
    int? id;
    await _save((repo) async {
      id = await repo.startTurn(
        AiTurnsCompanion.insert(
          sessionId: sessionId,
          createdAt: DateTime.now(),
          mediaType: kind,
          request: Value(request),
          prompt: prompt,
          contextTitles: jsonEncode(titles),
          status: TurnStatus.running,
          maxOutputTokens: _runtime.maxOutputTokens,
          randomSeed: Value(_chatSeed),
        ),
      );
    });
    return id;
  }

  Future<void> _finishTurn(
    int id, {
    required String status,
    required String reply,
    required Duration duration,
    String? error,
    ReplyStats? stats,
    int? inputTokens,
    int? peak,
  }) {
    return _save(
      (repo) => repo.updateTurn(
        id,
        AiTurnsCompanion(
          status: Value(status),
          error: Value(error),
          reply: Value(reply),
          inputTokens: Value(inputTokens),
          outputTokens: Value(stats?.outputTokens),
          tokensEstimated: Value(stats?.estimated ?? false),
          ttftMs: Value(stats?.timeToFirstToken?.inMilliseconds),
          durationMs: Value(duration.inMilliseconds),
          memoryPeakBytes: Value(peak),
        ),
      ),
    );
  }
}
