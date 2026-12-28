import 'package:freezed_annotation/freezed_annotation.dart';

import 'chat_message.dart';
import 'llm_types.dart';

part '../../../generated/modules/ask_ai/models/ask_ai_state.freezed.dart';

enum AskAiPhase {
  idle,
  preparing,
  downloading,
  loading,
  ready,
  generating,
  unloading;

  bool get isWorking =>
      this == preparing || this == downloading || this == loading;
}

enum AskAiNotice { downloadFailed, loadFailed, lowStorage, deleteFailed }

@freezed
abstract class AskAiState with _$AskAiState {
  const AskAiState._();

  const factory AskAiState({
    required String modelId,
    required AskAiBackend backend,
    @Default(AskAiPhase.idle) AskAiPhase phase,
    @Default(0) int downloadPercent,
    AskAiBackend? loadedBackend,
    @Default(<String>{}) Set<String> downloaded,

    /// True while a download waits for Wi-Fi.
    @Default(false) bool waitingForWifi,

    /// True while a model file is being deleted; every other action waits.
    @Default(false) bool deleting,

    /// Whole GB of RAM, null when the phone does not say.
    int? ramGb,
    int? freeBytes,
    @Default(<AskAiBackend>[AskAiBackend.cpu])
    List<AskAiBackend> availableBackends,
    AskAiNotice? notice,
    int? memoryAfterLoad,
    @Default(<ChatMessage>[]) List<ChatMessage> messages,
    @Default(false) bool chatFull,

    /// Tokens the model's context holds after the last reply; null before one.
    int? contextUsed,

    /// The model's context size, set with [contextUsed].
    int? contextWindow,

    /// The saved row of the open chat; null until it is written.
    int? sessionId,

    /// What to go back to when a switch from the chat fails or is cancelled.
    String? previousModelId,
    AskAiBackend? previousBackend,
  }) = _AskAiState;

  bool get busy =>
      deleting || (phase != AskAiPhase.idle && phase != AskAiPhase.ready);

  bool get loaded =>
      phase == AskAiPhase.ready || phase == AskAiPhase.generating;

  bool get working => phase.isWorking;

  bool get canInitialize => phase == AskAiPhase.idle && !deleting;

  bool get canStop => phase == AskAiPhase.generating;

  bool get canUnload => working || loaded;

  bool get canSend => phase == AskAiPhase.ready && !chatFull;

  bool get fellBack => loadedBackend != null && loadedBackend != backend;
}
