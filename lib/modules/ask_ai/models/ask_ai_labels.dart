import 'ask_ai_state.dart';
import 'llm_types.dart';

const askAiNoticeText = {
  AskAiNotice.downloadFailed:
      'The download failed. Check your connection and try again.',
  AskAiNotice.loadFailed:
      'The model could not be loaded. Try CPU or a smaller model.',
};

LlmModelInfo modelOf(List<LlmModelInfo> models, String id) =>
    models.firstWhere((m) => m.id == id, orElse: () => models.first);

String modelName(List<LlmModelInfo> models, String id) =>
    models.where((m) => m.id == id).map((m) => m.name).followedBy([id]).first;
