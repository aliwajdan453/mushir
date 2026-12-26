import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/foundations/app_colors.dart';
import '../../../core/design_system/foundations/app_space.dart';
import '../../../core/design_system/foundations/app_text.dart';
import '../models/ask_ai_state.dart';
import '../models/byte_format.dart';

/// The loaded model: name, where it runs and the memory it holds.
class AskAiCore extends StatelessWidget {
  const AskAiCore({super.key, required this.state, required this.name});

  final AskAiState state;
  final String name;

  @override
  Widget build(BuildContext context) {
    final backend = state.loadedBackend;
    final line = backend == null
        ? 'Ready'
        : state.fellBack
        ? '${state.backend.label} was not available. Ready on ${backend.label}.'
        : 'Ready on ${backend.label}';
    final memory = state.memoryAfterLoad;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.page,
        AppSpace.s8,
        AppSpace.page,
        0,
      ),
      child: Semantics(
        container: true,
        liveRegion: true,
        label: '$name. $line',
        child: ExcludeSemantics(
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadius.card),
            ),
            child: Padding(
              padding: const EdgeInsets.all(AppSpace.s16),
              child: SizedBox(
                width: double.infinity,
                child: Column(
                  key: const ValueKey('ask-ai-status'),
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name, style: AppText.headline),
                    const SizedBox(height: AppSpace.s4),
                    Text(line, style: AppText.callout),
                    if (memory != null) ...[
                      const SizedBox(height: AppSpace.s4),
                      Text(
                        'Using ${formatMemory(memory)}',
                        key: const ValueKey('ask-ai-memory'),
                        style: AppText.footnote.copyWith(
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
