enum AskAiBackend {
  cpu('CPU'),
  gpu('GPU');

  const AskAiBackend(this.label);

  final String label;
}

class LlmModelInfo {
  const LlmModelInfo({
    required this.id,
    required this.name,
    required this.sizeBytes,
    required this.file,
    this.titleLimit = 30,
    this.readsTaste = false,
  });

  final String id;
  final String name;
  final int sizeBytes;
  final String file;

  /// How many titles a search result should list for this model.
  final int titleLimit;

  /// The model can use liked titles, reviews and the taste profile.
  final bool readsTaste;
}

sealed class LlmException implements Exception {
  const LlmException([this.cause]);

  final Object? cause;
}

class LlmDownloadCancelled extends LlmException {
  const LlmDownloadCancelled();
}

class LlmDownloadFailed extends LlmException {
  const LlmDownloadFailed([super.cause, this.retryable = true]);

  /// False when trying again cannot help: refused, missing or no disk space.
  final bool retryable;
}

class LlmDeleteFailed extends LlmException {
  const LlmDeleteFailed([super.cause]);
}

class LlmLoadFailed extends LlmException {
  const LlmLoadFailed([super.cause]);
}

class LlmContextLimit extends LlmException {
  const LlmContextLimit([super.cause]);
}

class LlmGenerationFailed extends LlmException {
  const LlmGenerationFailed([super.cause]);
}

/// A function the model may call, as plain data; [parameters] is JSON Schema.
class LlmTool {
  const LlmTool({
    required this.name,
    required this.description,
    required this.parameters,
  });

  final String name;
  final String description;
  final Map<String, Object?> parameters;
}

/// Runs one call and returns data for the model; it never throws.
typedef LlmToolHandler = Future<Map<String, Object?>> Function(
  String name,
  Map<String, Object?> args,
);

/// What a reply stream reports, in order.
sealed class LlmEvent {
  const LlmEvent();
}

class LlmText extends LlmEvent {
  const LlmText(this.text);

  final String text;
}

/// Text streamed so far was written before a call and is not the answer.
class LlmDiscardText extends LlmEvent {
  const LlmDiscardText();
}

class LlmToolStarted extends LlmEvent {
  const LlmToolStarted(this.name, this.args);

  final String name;
  final Map<String, Object?> args;
}

class LlmToolFinished extends LlmEvent {
  const LlmToolFinished(this.name);

  final String name;
}

/// The call cap was hit with calls still pending; no answer followed.
class LlmToolLimit extends LlmEvent {
  const LlmToolLimit();
}
