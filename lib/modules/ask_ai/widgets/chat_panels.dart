import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/components/app_text_button.dart';
import '../../../core/design_system/components/filter_chip_button.dart';
import '../../../core/design_system/components/primary_button.dart';
import '../../../core/design_system/foundations/app_colors.dart';
import '../../../core/design_system/foundations/app_space.dart';
import '../../../core/design_system/foundations/app_text.dart';
import '../models/ask_ai_labels.dart';
import '../models/ask_ai_state.dart';
import '../models/llm_types.dart';
import 'thinking_indicator.dart';

const _starterPrompts = [
  'Suggest 5 movies',
  'Suggest 5 shows',
  'What should I watch tonight?',
];

/// Shown while the chat has no messages.
class ChatEmpty extends StatelessWidget {
  const ChatEmpty({super.key, required this.onPick});

  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpace.page),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'What are you in the mood for?',
            textAlign: TextAlign.center,
            style: AppText.heading,
          ),
          const SizedBox(height: AppSpace.s8),
          Text(
            'Ask about movies or shows, or start with one of these.',
            textAlign: TextAlign.center,
            style: AppText.body.copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: AppSpace.s20),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: AppSpace.s8,
            runSpacing: AppSpace.s8,
            children: [
              for (final prompt in _starterPrompts)
                FilterPill(
                  key: ValueKey('starter-$prompt'),
                  label: prompt,
                  selected: false,
                  onTap: () => onPick(prompt),
                ),
            ],
          ),
        ],
      ),
    ),
  );
}

/// Replaces the composer while a model downloads or loads inside the chat.
class ChatLoadingPanel extends StatelessWidget {
  const ChatLoadingPanel({
    super.key,
    required this.state,
    required this.model,
    required this.onCancel,
  });

  final AskAiState state;
  final LlmModelInfo model;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final downloading = state.phase == AskAiPhase.downloading;
    final waiting = downloading && state.waitingForWifi;
    return _Panel(
      children: [
        Center(
          child: ThinkingIndicator(
            label: waiting
                ? waitingText(state.downloadPercent)
                : downloading
                ? 'Downloading ${model.name}'
                : 'Loading ${model.name}',
            progress: downloading ? state.downloadPercent / 100 : null,
          ),
        ),
        if (waiting)
          const Text(
            waitingWifiNote,
            key: ValueKey('chat-footnote'),
            textAlign: TextAlign.center,
            style: AppText.footnote,
          ),
        AppTextButton(
          key: const ValueKey('chat-cancel'),
          label: 'Cancel',
          onPressed: onCancel,
        ),
      ],
    );
  }
}

/// Replaces the composer when no model is loaded; the messages stay readable.
class ChatUnloadedPanel extends StatelessWidget {
  const ChatUnloadedPanel({
    super.key,
    required this.state,
    required this.models,
    required this.onLoad,
    required this.onRestore,
    required this.onChoose,
  });

  final AskAiState state;
  final List<LlmModelInfo> models;
  final VoidCallback onLoad;
  final VoidCallback onRestore;
  final VoidCallback onChoose;

  @override
  Widget build(BuildContext context) {
    final notice = state.notice;
    final previous = state.previousModelId;
    final failed = notice != null;
    final model = modelOf(models, state.modelId);
    final free = state.freeBytes;
    final text = notice == AskAiNotice.lowStorage && free != null
        ? lowStorageText(model, free)
        : askAiNoticeText[notice];
    final message = failed
        ? '$text (${model.name})'
        : previous != null
        ? 'Loading was cancelled.'
        : 'The model was unloaded to free memory';
    return _Panel(
      children: [
        Text(
          message,
          key: const ValueKey('chat-unloaded'),
          textAlign: TextAlign.center,
          style: AppText.callout.copyWith(
            color: failed ? AppColors.danger : AppColors.ink,
          ),
        ),
        const SizedBox(height: AppSpace.s12),
        if (previous != null) ...[
          PrimaryButton(
            key: const ValueKey('chat-restore'),
            label: 'Load ${modelOf(models, previous).name}',
            onPressed: state.canInitialize ? onRestore : null,
          ),
          AppTextButton(
            key: const ValueKey('chat-choose'),
            label: 'Choose another model',
            onPressed: onChoose,
          ),
        ] else
          PrimaryButton(
            key: const ValueKey('chat-load'),
            label: 'Load and start a new chat',
            onPressed: state.canInitialize ? onLoad : null,
          ),
      ],
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.paddingOf(context).bottom;
    return ColoredBox(
      color: AppColors.canvas,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpace.page,
          AppSpace.s12,
          AppSpace.page,
          inset + AppSpace.s8,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    );
  }
}
