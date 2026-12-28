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

  /// The system instruction the open chat was really given, which can hold
  /// more than the one passed to [startChat].
  String get chatInstruction;

  /// Input token count of the last reply, null when the engine gave none.
  int? get lastInputTokens;

  /// Output token count of the last reply, null when the engine gave none.
  int? get lastOutputTokens;

  /// Opens one engine chat that remembers the messages sent to it; any
  /// previous chat is closed first. The model may call [tools].
  Future<void> startChat({
    required String systemInstruction,
    required int randomSeed,
    List<LlmTool> tools = const [],
  });

  /// Streams what the model does for [text]: answer text, calls to [tools]
  /// (each run by [onToolCall]) and, when a call comes, the order to discard
  /// the text so far. When [giveUp] turns true after a call, no more calls are
  /// run and the stream ends. A stopped reply leaves the chat usable.
  /// A turn that used a tool, or has [remember], keeps [remember] (else
  /// [text]) and [rememberReply] of the reply (else the reply) in the
  /// history, and the next send rebuilds the chat from that short history.
  Stream<LlmEvent> send(
    String text, {
    LlmToolHandler? onToolCall,
    bool Function()? giveUp,
    String? remember,
    String Function(String reply)? rememberReply,
  });

  /// Takes the last send's exchange out of the history, for a reply the app
  /// replaces; the next send rebuilds the chat.
  void forgetLastExchange();

  /// Tokens the model's context holds now, null when the engine cannot say.
  Future<int?> contextUsed();

  Future<void> stop();

  /// Closes the chat and keeps the model loaded. Safe to call twice.
  Future<void> endChat();

  /// Closes chat and model so the memory is released. Safe to call twice.
  Future<void> close();
}
