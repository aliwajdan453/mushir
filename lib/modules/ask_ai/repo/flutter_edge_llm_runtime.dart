import 'dart:io';

import 'package:background_downloader/background_downloader.dart'
    show FileDownloader, RequireWiFi;
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_edge_ai/flutter_edge_ai.dart';
import 'package:flutter_edge_ai_diagnostics/flutter_edge_ai_diagnostics.dart';
import 'package:flutter_edge_ai_litertlm/flutter_edge_ai_litertlm.dart';
import 'package:path_provider/path_provider.dart';

import '../models/llm_types.dart';
import '../models/model_fit.dart';
import '../models/token_meter.dart';
import 'llm_runtime.dart';
import 'model_cache.dart';

const _maxOutputTokens = 512;
const _noSpaceErrno = 28;

class FlutterEdgeLlmRuntime implements LlmRuntime {
  FlutterEdgeLlmRuntime();

  static final _variants =
      <String, ({LiteRtLmModel model, LiteRtLmVariant variant})>{
        for (final entry in [
          (LiteRtLmModels.lfm2_5_350m, LiteRtLmModels.lfm2_5_350m.int4V0200),
          (LiteRtLmModels.qwen3_0_6b, LiteRtLmModels.qwen3_0_6b.dynamicInt4),
          (
            LiteRtLmModels.qwen3_5_0_8b,
            LiteRtLmModels.qwen3_5_0_8b.mixed48H1024,
          ),
          (LiteRtLmModels.gemma4E2bIt, LiteRtLmModels.gemma4E2bIt.generic),
        ])
          entry.$1.id: (model: entry.$1, variant: entry.$2),
      };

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
    if (_isIosSimulator) return const [AskAiBackend.cpu];
    final here = _variantOf(modelId).backendsHere;
    final gpu =
        here.contains(PreferredBackend.gpu) &&
        (Platform.isIOS || androidGpuAllowed(modelId, ramGb));
    final cpu = !Platform.isIOS || here.contains(PreferredBackend.cpu);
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
    return _engine ??=
        FlutterEdgeAi.initialize(inferenceEngines: const [LiteRtLmEngine()])
            .onError<Object>((error, stack) {
              _engine = null;
              Error.throwWithStackTrace(error, stack);
            });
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
  Future<void> uninstall(String modelId) async {
    final file = _variantOf(modelId).file.installFilename;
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
  final _history = <Message>[];
  var _running = false;
  // After a stop the chat is rebuilt from the kept history before the next send.
  var _rebuild = false;
  var _closed = false;
  final _meter = TokenMeter();
  int? _inputTokens;
  int? _outputTokens;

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
  }) async {
    await endChat();
    _meter.reset();
    try {
      _chat = await _model.openChat(
        modelType: _variant.modelType,
        randomSeed: randomSeed,
        temperature: 0.7,
        topK: 20,
        topP: 0.8,
        maxOutputTokens: _maxOutputTokens,
        systemInstruction: systemInstruction,
      );
    } catch (error) {
      throw LlmGenerationFailed(error);
    }
  }

  @override
  Stream<String> send(
    String text, {
    String? remember,
    String Function(String reply)? rememberReply,
  }) async* {
    final chat = _chat;
    if (chat == null) throw LlmGenerationFailed(StateError('No open chat'));
    _inputTokens = null;
    _outputTokens = null;
    final reply = StringBuffer();
    var counted = false;
    // A small model copies earlier suggestions instead of reading the new list.
    final alone = remember != null;
    _running = true;
    try {
      if (_rebuild || (alone && _history.isNotEmpty)) {
        _rebuild = false;
        await chat.clearHistory(
          replayHistory: alone ? const [] : List.of(_history),
        );
        _meter.reset();
      }
      await chat.addQueryChunk(Message.text(text: text, isUser: true));
      await for (final response in chat.generateChatResponseAsync()) {
        if (response is TextResponse) {
          reply.write(response.token);
          yield response.token;
        }
      }
      _readTokens(chat);
      counted = true;
    } on ContextLimitException catch (error) {
      throw LlmContextLimit(error);
    } catch (error) {
      throw LlmGenerationFailed(error);
    } finally {
      _running = false;
      if (!counted) _skipReading(chat);
      if (reply.isNotEmpty) {
        final kept = remember ?? text;
        final full = reply.toString();
        final keptReply = rememberReply?.call(full) ?? full;
        _history
          ..add(Message.text(text: kept, isUser: true))
          ..add(Message.text(text: keptReply));
      }
      // The engine holds only this long exchange; replay the short history.
      if (alone) _rebuild = true;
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
    if (_running) _rebuild = true;
    await _chat?.stopGeneration();
  }

  @override
  Future<void> endChat() async {
    final chat = _chat;
    _chat = null;
    _history.clear();
    _rebuild = false;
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
