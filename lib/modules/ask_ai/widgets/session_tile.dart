import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/components/pressable.dart';
import '../../../core/design_system/foundations/app_colors.dart';
import '../../../core/design_system/foundations/app_space.dart';
import '../../../core/design_system/foundations/app_text.dart';
import '../models/markdown_text.dart';
import '../models/session_format.dart';
import '../models/session_stats.dart';

class SessionTile extends StatelessWidget {
  const SessionTile({
    super.key,
    required this.record,
    required this.name,
    required this.onTap,
  });

  final SessionRecord record;
  final String name;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final session = record.session;
    final stats = record.stats;
    final replies = record.turns.where((t) => t.reply.isNotEmpty);
    final preview = replies.isEmpty
        ? 'No replies'
        : markdownToPlainText(replies.last.reply);
    final detail = [
      formatDateTime(session.startedAt),
      '${stats.turnCount} ${stats.turnCount == 1 ? 'reply' : 'replies'}',
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.page,
        vertical: AppSpace.s4,
      ),
      child: Pressable(
        onTap: onTap,
        semanticLabel: '$name, $preview, $detail',
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadius.card),
          ),
          child: Padding(
            padding: const EdgeInsets.all(AppSpace.s16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: AppText.headline),
                const SizedBox(height: AppSpace.s4),
                Text(
                  preview,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.subhead,
                ),
                const SizedBox(height: AppSpace.s4),
                Text(detail, style: AppText.footnote),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
