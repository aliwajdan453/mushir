import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../../../core/database/ai_sessions_database.dart';
import '../../../core/design_system/components/app_text_button.dart';
import '../../../core/design_system/foundations/app_colors.dart';
import '../../../core/design_system/foundations/app_space.dart';
import '../../../core/design_system/foundations/app_text.dart';
import '../models/ai_action.dart';
import '../models/markdown_text.dart';
import '../models/session_format.dart';
import '../models/session_stats.dart';
import '../models/title_ref.dart';
import 'action_line.dart';
import 'chat_turn.dart';

class TurnCard extends StatefulWidget {
  const TurnCard({super.key, required this.turn, required this.contextTokens});

  final AiTurn turn;

  final int contextTokens;

  @override
  State<TurnCard> createState() => _TurnCardState();
}

class _TurnCardState extends State<TurnCard> {
  var _open = false;

  List<String> get _titles {
    try {
      final items = jsonDecode(widget.turn.contextTitles) as List<dynamic>;
      return [
        for (final item in items)
          if (item is Map<String, dynamic>) _titleLine(item),
      ];
    } catch (_) {
      // A damaged title list only hides this one section.
      return const [];
    }
  }

  String _titleLine(Map<String, dynamic> item) {
    final year = item['year'] == null ? '' : ' (${item['year']})';
    final rating = item['rating'] == null ? '' : ' · ${item['rating']}/5';
    return '${item['title']}$year$rating';
  }

  void _toggle() => setState(() => _open = !_open);

  @override
  Widget build(BuildContext context) {
    final turn = widget.turn;
    final rate = turnTokensPerSecond(turn);
    final fill = contextFill(turn, widget.contextTokens);
    final facts = [
      if (turn.ttftMs != null) 'First token ${formatMs(turn.ttftMs!)}',
      if (rate != null) formatRate(rate),
      if (turn.outputTokens != null)
        '${turn.outputTokens} tokens${turn.tokensEstimated ? ' (estimated)' : ''}',
      if (turn.inputTokens != null) '${turn.inputTokens} in',
      if (fill != null) 'Request ${formatPercent(fill)} of context',
      if (turn.durationMs != null) formatMs(turn.durationMs!),
    ].join(' · ');
    final titles = _open ? _titles : const <String>[];
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.page,
        vertical: AppSpace.s4,
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.card),
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.s16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '${formatDateTime(turn.createdAt)} · '
                '${turnStatusLabel(turn.status)}',
                style: AppText.footnote,
              ),
              const SizedBox(height: AppSpace.s8),
              Text(turnRequest(turn), style: AppText.headline),
              ActionLines(actions: AiAction.decode(turn.actions)),
              if (turn.reply.isNotEmpty) ...[
                const SizedBox(height: AppSpace.s8),
                Text(
                  markdownToPlainText(turn.reply),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.body,
                ),
              ],
              if (turn.error != null) ...[
                const SizedBox(height: AppSpace.s8),
                Text(
                  turn.error!,
                  style: AppText.callout.copyWith(color: AppColors.danger),
                ),
              ],
              if (facts.isNotEmpty) ...[
                const SizedBox(height: AppSpace.s8),
                Text(
                  facts,
                  style: AppText.footnote.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
              Align(
                alignment: Alignment.centerLeft,
                child: AppTextButton(
                  key: ValueKey('turn-prompt-${turn.id}'),
                  label: _open ? 'Hide prompt' : 'Show prompt',
                  onPressed: _toggle,
                ),
              ),
              if (_open) ...[
                Text(turn.prompt, style: AppText.subhead),
                if (titles.isNotEmpty) ...[
                  const SizedBox(height: AppSpace.s8),
                  Text(
                    TitleRef.offeredIn(turn.contextTitles).isEmpty
                        ? 'Titles used'
                        : 'Titles offered',
                    style: AppText.caption,
                  ),
                  Text(titles.join('\n'), style: AppText.footnote),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}
