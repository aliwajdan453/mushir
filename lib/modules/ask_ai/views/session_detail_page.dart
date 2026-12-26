import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/components/app_circle_button.dart';
import '../../../core/design_system/components/app_sliver_page.dart';
import '../../../core/design_system/components/empty_state.dart';
import '../../../core/design_system/foundations/app_colors.dart';
import '../../../core/design_system/foundations/app_icons.dart';
import '../../../core/router/app_navigator.dart';
import '../../../core/router/route_paths.dart';
import '../../../shared/titles/widgets/sliver_centered_state.dart';
import '../models/ask_ai_labels.dart';
import '../models/session_stats.dart';
import '../providers/ai_session_providers.dart';
import '../providers/llm_runtime_provider.dart';
import '../widgets/chat_turn.dart';

const _gap = Duration(minutes: 10);

class SessionDetailPage extends ConsumerWidget {
  const SessionDetailPage({super.key, required this.id});

  final int id;

  void _openInfo(WidgetRef ref) =>
      ref.read(appNavigatorProvider).push(AppRoutePaths.askAiSessionInfo(id));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(aiSessionDetailProvider(id));
    final models = ref.watch(llmRuntimeProvider).models;
    final record = detail.value;
    final name = record == null
        ? 'Session'
        : modelName(models, record.session.modelId);
    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: AppSliverPage(
        title: name,
        actions: [
          if (record != null)
            Tooltip(
              message: 'Session info',
              child: AppCircleButton(
                key: const ValueKey('session-info'),
                icon: AppIcons.info,
                semanticLabel: 'Session info',
                onPressed: () => _openInfo(ref),
              ),
            ),
        ],
        slivers: [
          if (record != null && record.turns.isEmpty)
            const SliverCenteredState(
              child: EmptyState(
                icon: AppIcons.askAi,
                title: 'No messages',
                message: 'Replies from this session will show up here.',
              ),
            )
          else if (record != null)
            _Chat(record: record)
          else if (detail.hasError || detail.value == null && !detail.isLoading)
            const SliverCenteredState(
              child: EmptyState(
                icon: AppIcons.error,
                title: 'Session not found',
                message: 'It may have been removed.',
              ),
            ),
        ],
      ),
    );
  }
}

class _Chat extends StatelessWidget {
  const _Chat({required this.record});

  final SessionRecord record;

  @override
  Widget build(BuildContext context) {
    final turns = record.turns;
    return SliverList.builder(
      itemCount: turns.length,
      itemBuilder: (context, i) {
        final turn = turns[i];
        final newBlock =
            i == 0 || turn.createdAt.difference(turns[i - 1].createdAt) > _gap;
        return Column(
          children: [
            if (newBlock) ChatTimeLabel(time: turn.createdAt),
            ChatTurn(key: ValueKey('turn-${turn.id}'), turn: turn),
          ],
        );
      },
    );
  }
}
