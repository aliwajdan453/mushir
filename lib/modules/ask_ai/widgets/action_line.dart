import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/components/pressable.dart';
import '../../../core/design_system/components/size_fade.dart';
import '../../../core/design_system/foundations/app_icons.dart';
import '../../../core/design_system/foundations/app_motion.dart';
import '../../../core/design_system/foundations/app_space.dart';
import '../../../core/design_system/foundations/app_text.dart';
import '../models/ai_action.dart';
import '../models/session_format.dart';
import 'thinking_indicator.dart';

const _shownTitles = 10;

/// What the model did in one reply, above its text; nothing when empty.
class ActionLines extends StatelessWidget {
  const ActionLines({super.key, required this.actions});

  final List<AiAction> actions;

  @override
  Widget build(BuildContext context) {
    if (actions.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < actions.length; i++)
          ActionLine(key: ValueKey('action-$i'), action: actions[i]),
      ],
    );
  }
}

/// One action: a quiet line that opens to show its details.
class ActionLine extends StatefulWidget {
  const ActionLine({super.key, required this.action});

  final AiAction action;

  @override
  State<ActionLine> createState() => _ActionLineState();
}

class _ActionLineState extends State<ActionLine> {
  var _open = false;

  void _toggle() => setState(() => _open = !_open);

  @override
  Widget build(BuildContext context) {
    final action = widget.action;
    if (action.outcome == AiActionOutcome.running) {
      return ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppSpace.minTarget),
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: ThinkingIndicator(label: action.label),
        ),
      );
    }
    final summary = actionSummary(action);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Pressable(
          onTap: _toggle,
          semanticLabel: '$summary, ${_open ? 'expanded' : 'collapsed'}',
          selected: _open,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppSpace.minTarget),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    summary,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.footnote,
                  ),
                ),
                const SizedBox(width: AppSpace.s8),
                AnimatedRotation(
                  turns: _open ? 0.5 : 0,
                  duration: AppMotion.of(context, AppMotion.quick),
                  curve: AppMotion.curve,
                  child: const AppIcon(AppIcons.expand, size: 16),
                ),
              ],
            ),
          ),
        ),
        SizeFade(
          child: _open
              ? Padding(
                  key: const ValueKey('action-details'),
                  padding: const EdgeInsets.only(bottom: AppSpace.s8),
                  child: SizedBox(
                    width: double.infinity,
                    child: Text(
                      actionDetails(action).join('\n'),
                      style: AppText.footnote,
                    ),
                  ),
                )
              : null,
        ),
      ],
    );
  }
}

/// The collapsed text: what was done, then how it ended.
String actionSummary(AiAction a) {
  final end =
      a.foundLabel ??
      switch (a.outcome) {
        AiActionOutcome.failed => 'Failed',
        AiActionOutcome.empty => 'None found',
        _ => null,
      };
  return end == null ? a.label : '${a.label} · $end';
}

/// Plain-word lines shown when a line is open.
List<String> actionDetails(AiAction a) {
  final lines = <String>[];
  for (final e in a.args.entries) {
    final value = _plain(e.value);
    if (value.isEmpty) continue;
    lines.add(
      e.key == 'model'
          ? 'The model asked for: $value'
          : '${_name(e.key)}: $value',
    );
  }
  if (a.relaxed.isNotEmpty) lines.add('Loosened: ${a.relaxed.join(', ')}');
  switch (a.outcome) {
    case AiActionOutcome.failed:
      lines.add('This did not work.');
    case AiActionOutcome.empty:
      lines.add('Nothing matched.');
    case _:
      break;
  }
  if (a.titles.isNotEmpty) {
    lines
      ..add('Returned:')
      ..addAll(a.titles.take(_shownTitles));
    final more = a.titles.length - _shownTitles;
    if (more > 0) lines.add('and $more more');
  }
  if (a.durationMs != null) lines.add('Took ${formatMs(a.durationMs!)}');
  final note = a.note?.trim();
  if (note != null && note.isNotEmpty) lines.add(note);
  return lines;
}

String _name(String key) {
  final words = key.replaceAll('_', ' ').trim();
  return words.isEmpty ? key : words[0].toUpperCase() + words.substring(1);
}

String _plain(Object? v) {
  if (v == null) return '';
  if (v is List) {
    return v.map(_plain).where((s) => s.isNotEmpty).join(', ');
  }
  if (v is Map) {
    return v.entries
        .map(
          (e) => '${e.key.toString().replaceAll('_', ' ')}: ${_plain(e.value)}',
        )
        .join(', ');
  }
  return '$v'.trim();
}
