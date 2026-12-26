import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/components/app_choice_section.dart';
import '../../../core/design_system/components/app_sheet.dart';
import '../../../core/design_system/components/app_text_button.dart';
import '../../../core/design_system/components/segmented_tabs.dart';
import '../../../core/design_system/foundations/app_space.dart';
import '../../../core/design_system/foundations/app_text.dart';
import '../../../core/router/overlay_navigation.dart';
import '../models/byte_format.dart';
import '../models/llm_types.dart';

String _modelDetail(LlmModelInfo model, {required bool downloaded}) => [
  formatBytes(model.sizeBytes),
  if (downloaded) 'Downloaded',
  ?model.note,
].join(' · ');

/// The model list; a box widget, so place it in a sliver adapter.
class ModelChoices extends StatelessWidget {
  const ModelChoices({
    super.key,
    required this.models,
    required this.selected,
    required this.downloaded,
    required this.onModel,
    this.onReselected,
  });

  final List<LlmModelInfo> models;
  final String selected;
  final Set<String> downloaded;
  final ValueChanged<String> onModel;
  final VoidCallback? onReselected;

  @override
  Widget build(BuildContext context) => AppChoiceSection<String>(
    keyPrefix: 'ask-ai-model',
    header: 'Models',
    choices: [
      for (final model in models)
        AppChoice(
          model.id,
          model.name,
          detail: _modelDetail(
            model,
            downloaded: downloaded.contains(model.id),
          ),
        ),
    ],
    selected: selected,
    onChanged: onModel,
    onReselected: onReselected,
  );
}

/// CPU or GPU, with the one line that explains the choice.
class RunOnControl extends StatelessWidget {
  const RunOnControl({
    super.key,
    required this.backend,
    required this.onBackend,
  });

  final AskAiBackend backend;
  final ValueChanged<AskAiBackend> onBackend;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      AppSpace.page,
      AppSpace.s16,
      AppSpace.page,
      AppSpace.s8,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Text('Run on', style: AppText.label),
            const SizedBox(width: AppSpace.s16),
            Expanded(
              child: SegmentedTabs<AskAiBackend>(
                keyPrefix: 'ask-ai-backend',
                options: [
                  for (final backend in AskAiBackend.values)
                    SegmentOption(backend, backend.label),
                ],
                selected: backend,
                onChanged: onBackend,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpace.s8),
        const Text(
          'GPU is faster. Choose CPU if it fails.',
          style: AppText.footnote,
        ),
      ],
    ),
  );
}

/// Pick a model or CPU/GPU from the chat; each pick loads it in a new chat.
Future<void> showModelSheet(
  BuildContext context, {
  required List<LlmModelInfo> models,
  required String selected,
  required AskAiBackend backend,
  required Set<String> downloaded,
  required bool startsNewChat,
  required ValueChanged<String> onModel,
  required ValueChanged<AskAiBackend> onBackend,
}) {
  return showAppSheet<void>(
    context,
    size: AppSheetSize.large,
    builder: (context, controller) => _ModelSheet(
      controller: controller,
      models: models,
      selected: selected,
      backend: backend,
      downloaded: downloaded,
      startsNewChat: startsNewChat,
      onModel: onModel,
      onBackend: onBackend,
    ),
  );
}

class _ModelSheet extends StatelessWidget {
  const _ModelSheet({
    required this.controller,
    required this.models,
    required this.selected,
    required this.backend,
    required this.downloaded,
    required this.startsNewChat,
    required this.onModel,
    required this.onBackend,
  });

  final ScrollController controller;
  final List<LlmModelInfo> models;
  final String selected;
  final AskAiBackend backend;
  final Set<String> downloaded;
  final bool startsNewChat;
  final ValueChanged<String> onModel;
  final ValueChanged<AskAiBackend> onBackend;

  void _close(BuildContext context) => context.dismissOverlay<void>();

  void _pickModel(BuildContext context, String id) {
    _close(context);
    onModel(id);
  }

  void _pickBackend(BuildContext context, AskAiBackend value) {
    _close(context);
    onBackend(value);
  }

  @override
  Widget build(BuildContext context) => AppSheetPage(
    title: 'Model',
    controller: controller,
    trailing: AppTextButton(
      key: const ValueKey('model-sheet-close'),
      label: 'Close',
      emphasized: true,
      onPressed: () => _close(context),
    ),
    slivers: [
      if (startsNewChat)
        const SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              AppSpace.page,
              AppSpace.s8,
              AppSpace.page,
              0,
            ),
            child: Text(
              'Switching starts a new chat.',
              key: ValueKey('model-sheet-note'),
              style: AppText.subhead,
            ),
          ),
        ),
      SliverToBoxAdapter(
        child: ModelChoices(
          models: models,
          selected: selected,
          downloaded: downloaded,
          onReselected: () => _close(context),
          onModel: (id) => _pickModel(context, id),
        ),
      ),
      SliverToBoxAdapter(
        child: RunOnControl(
          backend: backend,
          onBackend: (value) => _pickBackend(context, value),
        ),
      ),
    ],
  );
}
