import '../models/llm_types.dart';

/// The only door to the on-device engine; views and view models see no package types.
abstract interface class LlmRuntime {
  List<LlmModelInfo> get models;

  /// Backends this phone can try for [modelId]; never empty.
  List<AskAiBackend> backendsFor(String modelId, {int? ramGb});

  AskAiBackend defaultBackendFor(String modelId, {int? ramGb});

  String get platform;

  String get osVersion;

  int get maxOutputTokens;

  /// Starts the engine once, the first time it is needed.
  Future<void> ensureReady();

  Future<bool> isInstalled(String modelId);

  /// Downloads if missing, Wi-Fi only, then activates. Throws [LlmException].
  Future<void> install(String modelId, void Function(int percent) onProgress);

  /// Ends the running [install] with [LlmDownloadCancelled]; no-op otherwise.
  void cancelInstall();

  /// Deletes the model file; throws [LlmDeleteFailed].
  Future<void> uninstall(String modelId);

  Future<LlmSession> load(String modelId, AskAiBackend backend);

  /// Process memory footprint in bytes, or null when this device cannot say.
  Future<int?> memoryFootprint();
}

abstract interface class LlmSession {
  /// The backend the engine reports, null when it does not say.
  AskAiBackend? get loadedBackend;

  int get contextTokens;

  /// Input token count of the last reply, null when the engine gave none.
  int? get lastInputTokens;

  /// Output token count of the last reply, null when the engine gave none.
  int? get lastOutputTokens;

  /// Opens one engine chat that remembers every message sent to it; any
  /// previous chat is closed first.
  Future<void> startChat({
    required String systemInstruction,
    required int randomSeed,
  });

  /// Streams the answer text to [text]. A stopped reply leaves the chat usable.
  /// The chat's history keeps [remember] instead of [text], and
  /// [rememberReply] of the reply instead of the reply, when they are given,
  /// so a long exchange does not fill the context for good. With [remember]
  /// the model answers [text] without seeing the earlier messages.
  Stream<String> send(
    String text, {
    String? remember,
    String Function(String reply)? rememberReply,
  });

  Future<void> stop();

  /// Closes the chat and keeps the model loaded. Safe to call twice.
  Future<void> endChat();

  /// Closes chat and model so the memory is released. Safe to call twice.
  Future<void> close();
}
