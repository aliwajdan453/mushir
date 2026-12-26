import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/foundations/app_colors.dart';
import '../../../core/design_system/foundations/app_space.dart';
import '../../../core/design_system/foundations/app_text.dart';
import '../models/byte_format.dart';
import '../models/session_format.dart';
import '../models/session_stats.dart';

typedef _Row = (String, String?);

/// Summary, memory and performance. A row without a value is left out.
class SessionSummary extends StatelessWidget {
  const SessionSummary({super.key, required this.record});

  final SessionRecord record;

  @override
  Widget build(BuildContext context) {
    final stats = record.stats;
    final summary = _summaryRows(record, stats);
    final performance = _performanceRows(stats);
    final memory = _memoryRows(record, stats);
    return Padding(
      padding: const EdgeInsets.all(AppSpace.page),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Section(title: 'Session', rows: summary),
          if (memory.any((m) => m.$2 != null)) ...[
            const SizedBox(height: AppSpace.s16),
            _MemoryBars(entries: memory),
          ],
          if (performance.any((r) => r.$2 != null)) ...[
            const SizedBox(height: AppSpace.s16),
            _Section(title: 'Performance', rows: performance),
          ],
          const SizedBox(height: AppSpace.s16),
          Text(
            stats.turnCount == 0
                ? 'No replies in this session.'
                : 'Replies (${stats.turnCount})',
            style: AppText.headline,
          ),
        ],
      ),
    );
  }
}

List<_Row> _summaryRows(SessionRecord record, SessionStats stats) {
  final s = record.session;
  final requested = s.requestedBackend.toUpperCase();
  final active = s.activeBackend?.toUpperCase();
  return [
    ('Started', formatDateTime(s.startedAt)),
    (
      'Duration',
      stats.duration == null ? null : formatDuration(stats.duration!),
    ),
    ('Ended', endReasonLabel(s.endReason)),
    ('Model size', formatBytes(s.modelSizeBytes)),
    (
      'Backend',
      active == null || active == requested
          ? requested
          : 'Asked for $requested, ran on $active',
    ),
    ('Context', s.contextTokens > 0 ? '${s.contextTokens} tokens' : null),
    ('Download', s.downloadMs == null ? null : formatMs(s.downloadMs!)),
    ('Load', s.loadMs == null ? null : formatMs(s.loadMs!)),
    ('Device', deviceLabel(s.platform, s.osVersion)),
    ('Problem', s.error),
  ];
}

List<_Row> _performanceRows(SessionStats stats) => [
  (
    'Average speed',
    stats.averageTokensPerSecond == null
        ? null
        : formatRate(stats.averageTokensPerSecond!),
  ),
  (
    'Best speed',
    stats.bestTokensPerSecond == null
        ? null
        : formatRate(stats.bestTokensPerSecond!),
  ),
  (
    'Average first token',
    stats.averageFirstTokenMs == null
        ? null
        : formatMs(stats.averageFirstTokenMs!.round()),
  ),
  (
    'Tokens in / out',
    stats.totalInputTokens + stats.totalOutputTokens == 0
        ? null
        : '${stats.totalInputTokens} / ${stats.totalOutputTokens}',
  ),
  (
    'Largest request',
    stats.highestContextFill == null
        ? null
        : formatPercent(stats.highestContextFill!),
  ),
];

List<(String, int?)> _memoryRows(SessionRecord record, SessionStats stats) {
  final s = record.session;
  return [
    ('Before load', s.memoryBeforeBytes),
    ('Loaded', s.memoryLoadedBytes),
    ('Peak while replying', stats.memoryPeakBytes),
    ('After unload', s.memoryAfterUnloadBytes),
  ];
}

class _Card extends StatelessWidget {
  const _Card({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(AppRadius.card),
    ),
    child: Padding(
      padding: const EdgeInsets.all(AppSpace.s16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: AppText.headline),
          const SizedBox(height: AppSpace.s8),
          child,
        ],
      ),
    ),
  );
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.rows});

  final String title;
  final List<_Row> rows;

  @override
  Widget build(BuildContext context) {
    return _Card(
      title: title,
      child: Column(
        children: [
          for (final row in rows)
            if (row.$2 != null && row.$2!.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpace.s4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: Text(row.$1, style: AppText.subhead)),
                    const SizedBox(width: AppSpace.s12),
                    Flexible(
                      child: Text(
                        row.$2!,
                        textAlign: TextAlign.end,
                        style: AppText.callout.copyWith(
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}

class _MemoryBars extends StatelessWidget {
  const _MemoryBars({required this.entries});

  final List<(String, int?)> entries;

  @override
  Widget build(BuildContext context) {
    final values = [for (final e in entries) ?e.$2];
    final largest = values.reduce((a, b) => a > b ? a : b);
    return _Card(
      title: 'Memory',
      child: Column(
        children: [
          for (final entry in entries)
            if (entry.$2 != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpace.s4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(child: Text(entry.$1, style: AppText.subhead)),
                        Text(
                          formatMemory(entry.$2!),
                          style: AppText.callout.copyWith(
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpace.s4),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      child: ColoredBox(
                        color: AppColors.fill,
                        child: FractionallySizedBox(
                          alignment: Alignment.centerLeft,
                          widthFactor: largest == 0 ? 0 : entry.$2! / largest,
                          child: const SizedBox(
                            height: AppSpace.s8,
                            child: ColoredBox(color: AppColors.ink),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}
