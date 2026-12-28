import 'dart:async';
import 'dart:io';

import 'package:background_downloader/background_downloader.dart'
    show FileDownloader, RequireWiFi;
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_edge_ai/flutter_edge_ai.dart';
import 'package:flutter_edge_ai_diagnostics/flutter_edge_ai_diagnostics.dart';
import 'package:flutter_edge_ai_litertlm/flutter_edge_ai_litertlm.dart';
import 'package:path_provider/path_provider.dart';

import '../models/chat_memory.dart';
import '../models/llm_types.dart';
import '../models/token_meter.dart';
import 'llm_runtime.dart';
import 'model_cache.dart';

const _maxOutputTokens = 512;
const _noSpaceErrno = 28;
const _contextTokens = 4096;
// Two rounds of calls, then the answer.
const _maxToolTurns = 3;

// Models that get the text prompt read it as "only call on a command"; these
// examples show that a request for titles is one. Gemma 4 has its own format.
const _textToolExamples =
    'Example: "2 funny shows from 2010" -> {"name": "search_catalog", '
    '"parameters": {"kind": "tv", "genres": ["comedy"], "year_from": 2010, '
    '"year_to": 2010, "count": 2}}\n'
    'Example: "I am bored, what should I watch?" -> {"name": '
    '"search_catalog", "parameters": {}}\n'
    'Example: "who is in Heat?" -> {"name": "get_title_details", '
    '"parameters": {"title": "Heat"}}';

class FlutterEdgeLlmRuntime implements LlmRuntime {
  FlutterEdgeLlmRuntime();

  static final _variants =
      <String, ({LiteRtLmModel model, LiteRtLmVariant variant})>{
        for (final entry in [
          (LiteRtLmModels.qwen3_0_6b, LiteRtLmModels.qwen3_0_6b.dynamicInt4),
          (
            LiteRtLmModels.qwen2_5_1_5bInstruct,
            LiteRtLmModels.qwen2_5_1_5bInstruct.q8Ekv4096,
          ),
          (LiteRtLmModels.gemma4E2bIt, LiteRtLmModels.gemma4E2bIt.generic),
          (LiteRtLmModels.gemma4E4bIt, LiteRtLmModels.gemma4E4bIt.generic),
          (
            LiteRtLmModels.phi4MiniInstruct,
            LiteRtLmModels.phi4MiniInstruct.q8Ekv4096,
          ),
        ])
          entry.$1.id: (model: entry.$1, variant: entry.$2),
      };

  // Small models lose track of long lists.
  static final _titleLimits = <String, int>{
    LiteRtLmModels.gemma4E2bIt.id: 30,
    LiteRtLmModels.gemma4E4bIt.id: 30,
  };
  static const _defaultTitleLimit = 12;

  static final _readsTaste = {
    LiteRtLmModels.gemma4E2bIt.id,
    LiteRtLmModels.gemma4E4bIt.id,
  };

  static final _retiredFiles = [
    LiteRtLmModels.lfm2_5_350m.int4V0200.file.installFilename,
    LiteRtLmModels.qwen3_5_0_8b.mixed48H1024.file.installFilename,
  ];

  Future<void>? _engine;
  CancelToken? _token;

  @override
  late final List<LlmModelInfo> models = [
    for (final entry in _variants.values)
      LlmModelInfo(
        id: entry.model.id,
        name: entry.model.displayName,
        sizeBytes: entry.variant.file.sizeBytes,
        file: entry.variant.file.installFilename,
        titleLimit: _titleLimits[entry.model.id] ?? _defaultTitleLimit,
        readsTaste: _readsTaste.contains(entry.model.id),
      ),
  ];

  @override
  String get platform => Platform.operatingSystem;

  @override
  String get osVersion => Platform.operatingSystemVersion;

  @override
  int get maxOutputTokens => _maxOutputTokens;

  @override
  List<AskAiBackend> backendsFor(String modelId, {int? ramGb}) {
    if (!Platform.isIOS || _isIosSimulator) return const [AskAiBackend.cpu];
    final here = _variantOf(modelId).backendsHere;
    final gpu = here.contains(PreferredBackend.gpu);
    final cpu = here.contains(PreferredBackend.cpu);
    final backends = [if (cpu) AskAiBackend.cpu, if (gpu) AskAiBackend.gpu];
    return backends.isEmpty ? const [AskAiBackend.cpu] : backends;
  }

  @override
  AskAiBackend defaultBackendFor(String modelId, {int? ramGb}) {
    final backends = backendsFor(modelId, ramGb: ramGb);
    return Platform.isIOS && backends.contains(AskAiBackend.gpu)
        ? AskAiBackend.gpu
        : backends.first;
  }

  bool get _isIosSimulator =>
      Platform.isIOS &&
      (Platform.resolvedExecutable.contains('CoreSimulator') ||
          Platform.environment.containsKey('SIMULATOR_DEVICE_NAME') ||
          Platform.environment.containsKey('SIMULATOR_UDID'));

  @override
  Future<void> ensureReady() {
    return _engine ??= _start().onError<Object>((error, stack) {
      _engine = null;
      Error.throwWithStackTrace(error, stack);
    });
  }

  Future<void> _start() async {
    await FlutterEdgeAi.initialize(inferenceEngines: const [LiteRtLmEngine()]);
    await removeRetiredModels(
      files: _retiredFiles,
      isInstalled: FlutterEdgeAi.isModelInstalled,
      remove: _removeFile,
    );
  }

  LiteRtLmVariant _variantOf(String modelId) => _variants[modelId]!.variant;

  @override
  Future<bool> isInstalled(String modelId) {
    return FlutterEdgeAi.isModelInstalled(
      _variantOf(modelId).file.installFilename,
    );
  }

  @override
  Future<void> install(
    String modelId,
    void Function(int percent) onProgress,
  ) async {
    final token = _token = CancelToken();
    try {
      if (!await isInstalled(modelId)) await _requireWifi();
      await FlutterEdgeAi.installModelFromCatalog(_variantOf(modelId))
          .withCancelToken(token)
          .withProgress(onProgress)
          .install();
    } on LlmDownloadFailed {
      rethrow;
    } catch (error) {
      if (token.isCancelled || CancelToken.isCancel(error)) {
        throw const LlmDownloadCancelled();
      }
      throw LlmDownloadFailed(error, _retryable(error));
    } finally {
      if (_token == token) _token = null;
    }
  }

  /// The native call reports true once the rule is stored, not that tasks moved.
  Future<void> _requireWifi() async {
    try {
      final accepted = await FileDownloader().requireWiFi(
        RequireWiFi.forAllTasks,
      );
      if (accepted) return;
    } catch (error) {
      throw LlmDownloadFailed(error, false);
    }
    throw const LlmDownloadFailed(null, false);
  }

  static bool _retryable(Object error) {
    if (error is DownloadException) {
      return switch (error.error) {
        UnauthorizedError() || ForbiddenError() || NotFoundError() => false,
        _ => true,
      };
    }
    if (error is ModelStorageException) return false;
    if (error is FileSystemException) {
      return error.osError?.errorCode != _noSpaceErrno &&
          !error.message.toLowerCase().contains('no space');
    }
    return true;
  }

  @override
  Future<void> uninstall(String modelId) =>
      _removeFile(_variantOf(modelId).file.installFilename);

  Future<void> _removeFile(String file) async {
    try {
      await FlutterEdgeAi.uninstallModel(file);
    } catch (error) {
      throw LlmDeleteFailed(error);
    }
    try {
      await deleteModelCaches(await getApplicationSupportDirectory(), file);
    } catch (error) {
      // The model is gone; leftover caches must not report a failed delete.
      debugPrint('Ask AI could not clear the model caches: $error');
    }
  }

  @override
  void cancelInstall() {
    final token = _token;
    if (token != null && !token.isCancelled) token.cancel('Stopped by user');
  }

  @override
  Future<LlmSession> load(String modelId, AskAiBackend backend) async {
    final variant = _variantOf(modelId);
    try {
      final model = await FlutterEdgeAi.getActiveModel(
        defaults: variant.runtimeDefaults,
        maxTokens: _contextTokens,
        preferredBackend: switch (backend) {
          AskAiBackend.cpu => PreferredBackend.cpu,
          AskAiBackend.gpu => PreferredBackend.gpu,
        },
      );
      return _EdgeSession(model, variant);
    } catch (error) {
      throw LlmLoadFailed(error);
    }
  }

  @override
  Future<int?> memoryFootprint() async {
    if (!FlutterEdgeAiDiagnostics.isSupported) return null;
    try {
      return (await FlutterEdgeAiDiagnostics.memorySnapshot()).anonymousBytes;
    } on MemoryReadException {
      return null;
    }
  }
}

class _EdgeSession implements LlmSession {
  _EdgeSession(this._model, this._variant);

  final InferenceModel _model;
  final LiteRtLmVariant _variant;
  InferenceChat? _chat;
  final _memory = ChatMemory();
  var _running = false;
  var _stopRequested = false;
  // The send in progress; the next chat call waits for it to finish.
  Future<void>? _active;
  var _closed = false;
  final _meter = TokenMeter();
  int? _inputTokens;
  int? _outputTokens;
  var _instruction = '';

  @override
  String get chatInstruction => _instruction;

  @override
  AskAiBackend? get loadedBackend => switch (_model.activeBackend) {
    PreferredBackend.cpu => AskAiBackend.cpu,
    PreferredBackend.gpu => AskAiBackend.gpu,
    _ => null,
  };

  @override
  int get contextTokens => _model.maxTokens;

  @override
  int? get lastInputTokens => _inputTokens;

  @override
  int? get lastOutputTokens => _outputTokens;

  @override
  Future<void> startChat({
    required String systemInstruction,
    required int randomSeed,
    List<LlmTool> tools = const [],
  }) async {
    await endChat();
    _meter.reset();
    final text = tools.isNotEmpty && _variant.modelType != ModelType.gemma4;
    _instruction = text
        ? '$systemInstruction\n$_textToolExamples'
        : systemInstruction;
    try {
      _chat = await _model.openChat(
        modelType: _variant.modelType,
        randomSeed: randomSeed,
        temperature: 0.7,
        topK: 20,
        topP: 0.8,
        maxOutputTokens: _maxOutputTokens,
        systemInstruction: _instruction,
        tools: [
          for (final t in tools)
            Tool(
              name: t.name,
              description: t.description,
              parameters: Map<String, dynamic>.of(t.parameters),
            ),
        ],
        // The model decides when to call (toolChoice auto) and does not think.
        supportsFunctionCalls: tools.isNotEmpty,
      );
    } catch (error) {
      throw LlmGenerationFailed(error);
    }
  }

  @override
  Stream<LlmEvent> send(
    String text, {
    LlmToolHandler? onToolCall,
    bool Function()? giveUp,
    String? remember,
    String Function(String reply)? rememberReply,
  }) {
    final out = StreamController<LlmEvent>();
    var listening = true;
    out
      ..onListen = () {
        _active = _run(
          _active,
          out,
          () => listening,
          text,
          onToolCall,
          giveUp,
          remember,
          rememberReply,
        ).whenComplete(out.close);
      }
      ..onCancel = () => listening = false;
    return out.stream;
  }

  Future<void> _run(
    Future<void>? earlier,
    StreamController<LlmEvent> out,
    bool Function() listening,
    String text,
    LlmToolHandler? onToolCall,
    bool Function()? giveUp,
    String? remember,
    String Function(String reply)? rememberReply,
  ) async {
    void emit(LlmEvent event) {
      if (listening()) out.add(event);
    }

    // A stopped send may still be winding down.
    try {
      await earlier;
    } catch (_) {
      // Its own stream reported the error.
    }

    final chat = _chat;
    if (chat == null) {
      out.addError(LlmGenerationFailed(StateError('No open chat')));
      return;
    }
    _inputTokens = null;
    _outputTokens = null;
    _stopRequested = false;
    final answer = StringBuffer();
    var counted = false;
    var usedTool = false;
    var capped = false;
    _running = true;
    try {
      final replay = _memory.takeRebuild();
      if (replay != null) {
        await chat.clearHistory(replayHistory: _messages(replay));
        _meter.reset();
      }
      await chat.addQueryChunk(Message.text(text: text, isUser: true));
      final responses = chat.generateChatResponseWithTools(
        maxToolTurns: _maxToolTurns,
        isCancelled: () =>
            _stopRequested || !listening() || (giveUp?.call() ?? false),
        onMaxToolTurns: () => capped = true,
        onToolCall: (call) async {
          usedTool = true;
          answer.clear();
          final args = Map<String, Object?>.of(call.args);
          emit(const LlmDiscardText());
          emit(LlmToolStarted(call.name, args));
          final result = await _callTool(onToolCall, call.name, args);
          emit(LlmToolFinished(call.name));
          return result;
        },
      );
      await for (final response in responses) {
        if (response is! TextResponse) continue;
        answer.write(response.token);
        emit(LlmText(response.token));
      }
      _readTokens(chat);
      counted = true;
      if (capped) emit(const LlmToolLimit());
    } on ContextLimitException catch (error) {
      out.addError(LlmContextLimit(error));
    } catch (error) {
      out.addError(LlmGenerationFailed(error));
    } finally {
      _running = false;
      if (!counted) _skipReading(chat);
      _memory.finishSend(
        text: text,
        reply: answer.toString(),
        usedTool: usedTool,
        remember: remember,
        rememberReply: rememberReply,
      );
      // A stopped reply is in the engine chat, cut short; rebuild from history.
      if (_stopRequested || !listening()) _memory.markRebuild();
    }
  }

  Future<Map<String, dynamic>> _callTool(
    LlmToolHandler? handler,
    String name,
    Map<String, Object?> args,
  ) async {
    if (handler == null) return {'error': 'No function is available.'};
    try {
      return Map<String, dynamic>.of(await handler(name, args));
    } catch (error) {
      debugPrint('Ask AI function $name failed: $error');
      return {'error': 'The call failed.'};
    }
  }

  List<Message> _messages(List<ChatExchange> history) => [
    for (final e in history) ...[
      Message.text(text: e.user, isUser: true),
      Message.text(text: e.reply),
    ],
  ];

  @override
  void forgetLastExchange() => _memory.forgetLast();

  @override
  Future<int?> contextUsed() async {
    try {
      return await _chat?.contextTokens();
    } catch (_) {
      // The ring is optional; an engine that cannot count shows nothing.
      return null;
    }
  }

  void _readTokens(InferenceChat chat) {
    try {
      final metrics = chat.session.getSessionMetrics();
      final reply = _meter.take(
        input: metrics.inputTokens,
        output: metrics.outputTokens,
      );
      _inputTokens = reply.input;
      _outputTokens = reply.output;
    } catch (_) {
      // Metrics are optional; the caller falls back to counting chunks.
      _meter.invalidate();
    }
  }

  /// After a stopped or failed reply: move the baseline past what it counted.
  void _skipReading(InferenceChat chat) {
    try {
      final metrics = chat.session.getSessionMetrics();
      _meter.take(input: metrics.inputTokens, output: metrics.outputTokens);
    } catch (_) {
      _meter.invalidate();
    }
  }

  @override
  Future<void> stop() async {
    _stopRequested = true;
    if (_running) _memory.markRebuild();
    await _chat?.stopGeneration();
  }

  @override
  Future<void> endChat() async {
    await _active;
    final chat = _chat;
    _chat = null;
    _memory.clear();
    await chat?.close();
  }

  @override
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    try {
      await endChat();
    } finally {
      await _model.close();
    }
  }
}
