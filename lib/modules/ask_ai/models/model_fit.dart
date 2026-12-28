import 'llm_types.dart';

const int _bytesPerGb = 1 << 30;
const int storageHeadroomBytes = 500 * 1000 * 1000;

const Map<String, int> modelMinRamGb = {
  'qwen3-0.6b': 4,
  'qwen2.5-1.5b-instruct': 6,
  'gemma-4-e2b-it': 8,
  'gemma-4-e4b-it': 12,
  'phi-4-mini-instruct': 12,
};

const String _smallModelId = 'qwen3-0.6b';
const String _largeModelId = 'qwen2.5-1.5b-instruct';

/// Never chosen for the user; they must pick these themselves.
const Set<String> _neverPreselected = {
  'gemma-4-e2b-it',
  'gemma-4-e4b-it',
  'phi-4-mini-instruct',
};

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
            !_neverPreselected.contains(m.id),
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
