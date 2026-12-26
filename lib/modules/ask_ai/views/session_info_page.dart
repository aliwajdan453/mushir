import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/components/app_sliver_page.dart';
import '../../../core/design_system/components/empty_state.dart';
import '../../../core/design_system/foundations/app_colors.dart';
import '../../../core/design_system/foundations/app_icons.dart';
import '../../../shared/titles/widgets/sliver_centered_state.dart';
import '../providers/ai_session_providers.dart';
import '../widgets/session_summary.dart';
import '../widgets/turn_card.dart';

class SessionInfoPage extends ConsumerWidget {
  const SessionInfoPage({super.key, required this.id});

  final int id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(aiSessionDetailProvider(id));
    final record = detail.value;
    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: AppSliverPage(
        title: 'Session info',
        slivers: [
          if (record != null) ...[
            SliverToBoxAdapter(child: SessionSummary(record: record)),
            SliverList.builder(
              itemCount: record.turns.length,
              itemBuilder: (context, i) => TurnCard(
                key: ValueKey('turn-${record.turns[i].id}'),
                turn: record.turns[i],
                contextTokens: record.session.contextTokens,
              ),
            ),
          ] else if (detail.hasError ||
              detail.value == null && !detail.isLoading)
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
