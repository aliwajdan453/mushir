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
  });

  final String id;
  final String name;
  final int sizeBytes;
  final String file;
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
