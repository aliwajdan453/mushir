import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/foundations/app_motion.dart';
import '../models/ask_ai_labels.dart';
import '../models/ask_ai_state.dart';
import '../models/llm_types.dart';
import '../models/model_fit.dart';
import 'ask_ai_core.dart';
import 'model_dialogs.dart';
import 'model_sheet.dart';

/// The status card, the model list and the CPU/GPU control.
class AskAiSetup extends StatelessWidget {
  const AskAiSetup({
    super.key,
    required this.state,
    required this.models,
    required this.onModel,
    required this.onBackend,
    required this.onDelete,
  });

  final AskAiState state;
  final List<LlmModelInfo> models;
  final ValueChanged<String> onModel;
  final ValueChanged<AskAiBackend> onBackend;
  final ValueChanged<String> onDelete;

  Future<void> _pick(BuildContext context, String id) async {
    if (tooBig(id, state.ramGb)) {
      final ok = await confirmTooBig(context, modelOf(models, id));
      if (!ok || !context.mounted) return;
    }
    onModel(id);
  }

  Future<void> _delete(BuildContext context, String id) async {
    final ok = await confirmDelete(
      context,
      modelOf(models, id),
      loaded: state.loaded && state.modelId == id,
    );
    if (ok) onDelete(id);
  }

  @override
  Widget build(BuildContext context) {
    final locked = state.busy;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (state.loaded)
          AskAiCore(state: state, name: modelOf(models, state.modelId).name),
        IgnorePointer(
          ignoring: locked,
          child: AnimatedOpacity(
            opacity: locked ? 0.5 : 1,
            duration: AppMotion.of(context, AppMotion.quick),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ModelChoices(
                  models: models,
                  selected: state.modelId,
                  downloaded: state.downloaded,
                  ramGb: state.ramGb,
                  onModel: (id) => unawaited(_pick(context, id)),
                  onDelete: (id) => unawaited(_delete(context, id)),
                  canDelete: !locked,
                ),
                RunOnControl(
                  backends: state.availableBackends,
                  backend: state.backend,
                  onBackend: onBackend,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
