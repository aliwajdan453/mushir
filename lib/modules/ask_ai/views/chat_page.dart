import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/components/app_menu_button.dart';
import '../../../core/design_system/components/app_top_bar.dart';
import '../../../core/design_system/foundations/app_colors.dart';
import '../../../core/design_system/foundations/app_icons.dart';
import '../../../core/router/app_navigator.dart';
import '../../../core/router/route_paths.dart';
import '../models/ask_ai_labels.dart';
import '../models/ask_ai_state.dart';
import '../providers/llm_runtime_provider.dart';
import '../view_models/ask_ai.dart';
import '../widgets/chat_composer.dart';
import '../widgets/chat_message_list.dart';
import '../widgets/chat_model_title.dart';
import '../widgets/chat_panels.dart';
import '../widgets/model_sheet.dart';

enum _MenuAction { newChat, info, unload }

void _pickModel(BuildContext context, WidgetRef ref) {
  final state = ref.read(askAiProvider);
  final model = ref.read(askAiProvider.notifier);
  showModelSheet(
    context,
    models: ref.read(llmRuntimeProvider).models,
    selected: state.modelId,
    backend: state.backend,
    downloaded: state.downloaded,
    backends: state.availableBackends,
    ramGb: state.ramGb,
    startsNewChat: state.messages.isNotEmpty,
    onModel: (id) => model.switchTo(modelId: id),
    onBackend: (backend) => model.switchTo(backend: backend),
  );
}

class ChatPage extends ConsumerWidget {
  const ChatPage({super.key});

  void _info(WidgetRef ref, int id) =>
      ref.read(appNavigatorProvider).push(AppRoutePaths.askAiSessionInfo(id));

  void _menu(WidgetRef ref, _MenuAction action) {
    final model = ref.read(askAiProvider.notifier);
    switch (action) {
      case _MenuAction.newChat:
        model.newChat();
      case _MenuAction.info:
        final id = ref.read(askAiProvider).sessionId;
        if (id != null) _info(ref, id);
      case _MenuAction.unload:
        model.unload();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (:modelId, :loaded, :sessionId) = ref.watch(
      askAiProvider.select(
        (s) => (modelId: s.modelId, loaded: s.loaded, sessionId: s.sessionId),
      ),
    );
    final models = ref.watch(llmRuntimeProvider).models;
    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppTopBar(
        middle: ChatModelTitle(
          name: modelOf(models, modelId).name,
          onTap: () => _pickModel(context, ref),
        ),
        actions: [
          if (loaded || sessionId != null)
            AppMenuButton<_MenuAction>(
              key: const ValueKey('chat-menu'),
              icon: AppIcons.more,
              tooltip: 'More',
              items: [
                if (loaded)
                  const AppMenuItem(
                    value: _MenuAction.newChat,
                    label: 'New chat',
                  ),
                if (sessionId != null)
                  const AppMenuItem(
                    value: _MenuAction.info,
                    label: 'Session info',
                  ),
                if (loaded)
                  const AppMenuItem(
                    value: _MenuAction.unload,
                    label: 'Unload model',
                    destructive: true,
                  ),
              ],
              onSelected: (action) => _menu(ref, action),
            ),
        ],
      ),
      body: const Column(
        children: [
          Expanded(child: _ChatBody()),
          _ChatBottom(),
        ],
      ),
    );
  }
}

class _ChatBody extends ConsumerWidget {
  const _ChatBody();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (:messages, :replying, :loaded) = ref.watch(
      askAiProvider.select(
        (s) => (
          messages: s.messages,
          replying: s.phase == AskAiPhase.generating,
          loaded: s.loaded,
        ),
      ),
    );
    final model = ref.read(askAiProvider.notifier);
    if (messages.isEmpty && !replying) {
      return loaded ? ChatEmpty(onPick: model.send) : const SizedBox.shrink();
    }
    return ChatMessageList(
      messages: messages,
      replying: replying,
      onRetry: model.retry,
      onNewChat: model.newChat,
    );
  }
}

class _ChatBottom extends ConsumerWidget {
  const _ChatBottom();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(askAiProvider);
    final model = ref.read(askAiProvider.notifier);
    final models = ref.watch(llmRuntimeProvider).models;
    if (state.loaded) {
      return ChatComposer(
        replying: state.phase == AskAiPhase.generating,
        enabled: !state.chatFull,
        onSend: model.send,
        onStop: model.stop,
      );
    }
    if (state.working) {
      return ChatLoadingPanel(
        state: state,
        model: modelOf(models, state.modelId),
        onCancel: model.cancelLoad,
      );
    }
    return ChatUnloadedPanel(
      state: state,
      models: models,
      onLoad: model.initialize,
      onRestore: model.restorePrevious,
      onChoose: () => _pickModel(context, ref),
    );
  }
}
