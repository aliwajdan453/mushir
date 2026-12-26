import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/components/app_circle_button.dart';
import '../../../core/design_system/components/app_sliver_page.dart';
import '../../../core/design_system/foundations/app_colors.dart';
import '../../../core/design_system/foundations/app_icons.dart';
import '../../../core/design_system/foundations/app_space.dart';
import '../../../core/design_system/foundations/app_text.dart';
import '../models/ask_ai_labels.dart';
import '../models/ask_ai_state.dart';
import '../models/llm_types.dart';
import 'ask_ai_bottom_bar.dart';
import 'ask_ai_setup.dart';

/// The Ask AI tab: a titled page and the action area pinned below it.
class AskAiStage extends StatelessWidget {
  const AskAiStage({
    super.key,
    required this.state,
    required this.models,
    required this.onModel,
    required this.onBackend,
    required this.onLoad,
    required this.onOpen,
    required this.onCancel,
    required this.onUnload,
    required this.onHistory,
  });

  final AskAiState state;
  final List<LlmModelInfo> models;
  final ValueChanged<String> onModel;
  final ValueChanged<AskAiBackend> onBackend;
  final VoidCallback onLoad;
  final VoidCallback onOpen;
  final VoidCallback onCancel;
  final VoidCallback onUnload;
  final VoidCallback onHistory;

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.paddingOf(context).bottom;
    return Column(
      children: [
        Expanded(
          child: MediaQuery.removePadding(
            context: context,
            removeBottom: true,
            child: AppSliverPage(
              title: 'Ask AI',
              actions: [
                AppCircleButton(
                  key: const ValueKey('ask-ai-sessions'),
                  icon: AppIcons.history,
                  semanticLabel: 'Past chats',
                  onPressed: onHistory,
                ),
              ],
              pinned: const Padding(
                padding: EdgeInsets.fromLTRB(
                  AppSpace.page,
                  AppSpace.s4,
                  AppSpace.page,
                  AppSpace.s12,
                ),
                child: Text(
                  'Ask about movies and shows. It runs on this phone.',
                  style: AppText.subhead,
                ),
              ),
              slivers: [
                SliverToBoxAdapter(
                  child: AskAiSetup(
                    state: state,
                    models: models,
                    onModel: onModel,
                    onBackend: onBackend,
                  ),
                ),
              ],
            ),
          ),
        ),
        ColoredBox(
          color: AppColors.canvas,
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              AppSpace.page,
              AppSpace.s8,
              AppSpace.page,
              inset,
            ),
            child: AskAiBottomBar(
              state: state,
              model: modelOf(models, state.modelId),
              onLoad: onLoad,
              onOpen: onOpen,
              onCancel: onCancel,
              onUnload: onUnload,
            ),
          ),
        ),
      ],
    );
  }
}
