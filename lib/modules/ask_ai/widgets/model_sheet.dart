import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/components/app_choice_section.dart';
import '../../../core/design_system/components/app_sheet.dart';
import '../../../core/design_system/components/app_text_button.dart';
import '../../../core/design_system/components/segmented_tabs.dart';
import '../../../core/design_system/components/size_fade.dart';
import '../../../core/design_system/foundations/app_icons.dart';
import '../../../core/design_system/foundations/app_space.dart';
import '../../../core/design_system/foundations/app_text.dart';
import '../../../core/router/overlay_navigation.dart';
import '../models/ask_ai_labels.dart';
import '../models/llm_types.dart';
import '../models/model_fit.dart';
import 'model_dialogs.dart';

/// The model list; a box widget, so place it in a sliver adapter.
class ModelChoices extends StatelessWidget {
  const ModelChoices({
    super.key,
    required this.models,
    required this.selected,
    required this.downloaded,
    required this.ramGb,
    required this.onModel,
    this.onReselected,
    this.onDelete,
    this.canDelete = true,
  });

  final List<LlmModelInfo> models;
  final String selected;
  final Set<String> downloaded;
  final int? ramGb;
  final ValueChanged<String> onModel;
  final VoidCallback? onReselected;

  /// Adds a delete action to downloaded rows; null leaves it out.
  final ValueChanged<String>? onDelete;
  final bool canDelete;

  AppChoiceAction? _delete(LlmModelInfo model) {
    final onDelete = this.onDelete;
    if (onDelete == null || !downloaded.contains(model.id)) return null;
    return AppChoiceAction(
      key: ValueKey('ask-ai-delete-${model.id}'),
      icon: AppIcons.trash,
      semanticLabel: 'Delete ${model.name}',
      onPressed: canDelete ? () => onDelete(model.id) : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final recommended = recommendedModelId(models, ramGb);
    return AppChoiceSection<String>(
      keyPrefix: 'ask-ai-model',
      header: 'Models',
      choices: [
        for (final model in models)
          AppChoice(
            model.id,
            model.name,
            detail: modelDetail(
              model,
              downloaded: downloaded.contains(model.id),
              recommended: model.id == recommended,
              ramGb: ramGb,
            ),
            action: _delete(model),
          ),
      ],
      selected: selected,
      onChanged: onModel,
      onReselected: onReselected,
    );
  }
}

/// CPU or GPU, shown only when the model can run on both.
class RunOnControl extends StatelessWidget {
  const RunOnControl({
    super.key,
    required this.backends,
    required this.backend,
    required this.onBackend,
  });

  final List<AskAiBackend> backends;
  final AskAiBackend backend;
  final ValueChanged<AskAiBackend> onBackend;

  @override
  Widget build(BuildContext context) => SizeFade(
    child: backends.length < 2
        ? null
        : Padding(
            key: const ValueKey('ask-ai-run-on'),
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
                          for (final option in backends)
                            SegmentOption(option, option.label),
                        ],
                        selected: backend,
                        onChanged: onBackend,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpace.s8),
                const Text(
                  'GPU can be faster. Choose CPU if it fails.',
                  style: AppText.footnote,
                ),
              ],
            ),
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
  required List<AskAiBackend> backends,
  required int? ramGb,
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
      backends: backends,
      ramGb: ramGb,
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
    required this.backends,
    required this.ramGb,
    required this.startsNewChat,
    required this.onModel,
    required this.onBackend,
  });

  final ScrollController controller;
  final List<LlmModelInfo> models;
  final String selected;
  final AskAiBackend backend;
  final Set<String> downloaded;
  final List<AskAiBackend> backends;
  final int? ramGb;
  final bool startsNewChat;
  final ValueChanged<String> onModel;
  final ValueChanged<AskAiBackend> onBackend;

  void _close(BuildContext context) => context.dismissOverlay<void>();

  // Asked before the sheet closes, while its context is still alive.
  Future<void> _pickModel(BuildContext context, String id) async {
    if (tooBig(id, ramGb)) {
      final ok = await confirmTooBig(context, modelOf(models, id));
      if (!ok || !context.mounted) return;
    }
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
          ramGb: ramGb,
          onReselected: () => _close(context),
          onModel: (id) => unawaited(_pickModel(context, id)),
        ),
      ),
      SliverToBoxAdapter(
        child: RunOnControl(
          backends: backends,
          backend: backend,
          onBackend: (value) => _pickBackend(context, value),
        ),
      ),
    ],
  );
}
