import 'ask_ai_state.dart';
import 'byte_format.dart';
import 'llm_types.dart';
import 'model_fit.dart';

const askAiNoticeText = {
  AskAiNotice.downloadFailed:
      'The download failed. Check your connection and try again.',
  AskAiNotice.loadFailed:
      'The model could not be loaded. Try CPU or a smaller model.',
  AskAiNotice.lowStorage: 'Not enough free space for this model.',
  AskAiNotice.deleteFailed: 'Could not delete that model. Try again.',
};

LlmModelInfo modelOf(List<LlmModelInfo> models, String id) =>
    models.firstWhere((m) => m.id == id, orElse: () => models.first);

/// Old sessions can name a model that has left the list.
const _retiredModelNames = {
  'lfm2.5-350m': 'LFM2.5 350M',
  'qwen3.5-0.8b': 'Qwen3.5 0.8B',
};

String modelName(List<LlmModelInfo> models, String id) => models
    .where((m) => m.id == id)
    .map((m) => m.name)
    .followedBy([_retiredModelNames[id] ?? id])
    .first;

const downloadWifiNote = 'Downloads use Wi-Fi only.';
const waitingWifiNote = 'Continues when you are back on Wi-Fi.';

String waitingText(int percent) =>
    percent > 0 ? 'Waiting for Wi-Fi · $percent%' : 'Waiting for Wi-Fi';

String waitingSemantics(int percent) =>
    percent > 0 ? 'Waiting for Wi-Fi, $percent percent' : 'Waiting for Wi-Fi';

String lowStorageText(LlmModelInfo model, int freeBytes) =>
    'Needs ${formatBytes(bytesNeeded(model))} free. '
    'You have ${formatBytes(freeBytes)}.';

/// The plain details under a model row.
String modelDetail(
  LlmModelInfo model, {
  required bool downloaded,
  required bool recommended,
  required int? ramGb,
}) => [
  formatBytes(model.sizeBytes),
  if (downloaded) 'Downloaded',
  if (recommended) 'Recommended',
  if (tooBig(model.id, ramGb)) 'Needs ${modelMinRamGb[model.id]} GB of RAM',
].join(' · ');
