import 'llm_types.dart';

const int _bytesPerGb = 1 << 30;
const int storageHeadroomBytes = 500 * 1000 * 1000;

const Map<String, int> modelMinRamGb = {
  'lfm2.5-350m': 0,
  'qwen3-0.6b': 4,
  'qwen3.5-0.8b': 6,
  'gemma-4-e2b-it': 8,
};

const String _smallModelId = 'lfm2.5-350m';
const String _largeModelId = 'qwen3.5-0.8b';
const String _gemmaId = 'gemma-4-e2b-it';

/// Whole GB rounded up, so a 4 GB phone reporting 3.56 GiB counts as 4.
int? ramGb(int? totalRamBytes) =>
    totalRamBytes == null ? null : (totalRamBytes / _bytesPerGb).ceil();

bool tooBig(
  String modelId,
  int? ramGb, {
  Map<String, int> minGb = modelMinRamGb,
}) => ramGb != null && ramGb < (minGb[modelId] ?? 0);

String recommendedModelId(List<LlmModelInfo> models, int? ramGb) {
  final id = switch (ramGb) {
    null || < 6 => _smallModelId,
    _ => _largeModelId,
  };
  return models.any((m) => m.id == id) ? id : models.first.id;
}

String preselectedModelId(
  List<LlmModelInfo> models,
  Set<String> downloadedIds,
  int? ramGb, {
  Map<String, int> minGb = modelMinRamGb,
}) {
  final recommended = recommendedModelId(models, ramGb);
  final fitting = models
      .where(
        (m) =>
            downloadedIds.contains(m.id) &&
            !tooBig(m.id, ramGb, minGb: minGb) &&
            m.id != _gemmaId,
      )
      .toList();
  if (fitting.isEmpty) return recommended;
  if (fitting.any((m) => m.id == recommended)) return recommended;
  return (fitting..sort((a, b) => b.sizeBytes.compareTo(a.sizeBytes))).first.id;
}

int bytesNeeded(LlmModelInfo model) => model.sizeBytes + storageHeadroomBytes;

int storageShortfall(LlmModelInfo model, int? freeBytes) {
  if (freeBytes == null) return 0;
  final missing = bytesNeeded(model) - freeBytes;
  return missing > 0 ? missing : 0;
}

bool androidGpuAllowed(String modelId, int? ramGb) =>
    modelId == _smallModelId && ramGb != null && ramGb >= 4;
