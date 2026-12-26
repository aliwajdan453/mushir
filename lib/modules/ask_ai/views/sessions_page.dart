import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/components/app_sliver_page.dart';
import '../../../core/design_system/components/empty_state.dart';
import '../../../core/design_system/foundations/app_colors.dart';
import '../../../core/design_system/foundations/app_icons.dart';
import '../../../core/design_system/foundations/app_space.dart';
import '../../../core/router/app_navigator.dart';
import '../../../core/router/route_paths.dart';
import '../../../shared/titles/widgets/sliver_centered_state.dart';
import '../models/ask_ai_labels.dart';
import '../providers/ai_session_providers.dart';
import '../providers/llm_runtime_provider.dart';
import '../widgets/session_tile.dart';

class SessionsPage extends ConsumerWidget {
  const SessionsPage({super.key});

  void _openSession(WidgetRef ref, int id) =>
      ref.read(appNavigatorProvider).push(AppRoutePaths.askAiSession(id));

  void _retry(WidgetRef ref) => ref.invalidate(aiSessionListProvider);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessions = ref.watch(aiSessionListProvider);
    final models = ref.watch(llmRuntimeProvider).models;
    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: AppSliverPage(
        title: 'Sessions',
        slivers: [
          switch (sessions) {
            AsyncData(:final value) when value.isEmpty =>
              const SliverCenteredState(
                child: EmptyState(
                  icon: AppIcons.history,
                  title: 'No sessions yet',
                  message: 'Each time you load a model, it is saved here.',
                ),
              ),
            AsyncData(:final value) => SliverPadding(
              padding: const EdgeInsets.only(top: AppSpace.s12),
              sliver: SliverList.builder(
                itemCount: value.length,
                itemBuilder: (context, i) => SessionTile(
                  key: ValueKey('session-${value[i].session.id}'),
                  record: value[i],
                  name: modelName(models, value[i].session.modelId),
                  onTap: () => _openSession(ref, value[i].session.id),
                ),
              ),
            ),
            AsyncError() => SliverCenteredState(
              child: EmptyState(
                icon: AppIcons.error,
                title: 'Could not open sessions',
                message: 'Something went wrong on this phone.',
                actionLabel: 'Retry',
                onAction: () => _retry(ref),
              ),
            ),
            _ => const SliverToBoxAdapter(),
          },
        ],
      ),
    );
  }
}
