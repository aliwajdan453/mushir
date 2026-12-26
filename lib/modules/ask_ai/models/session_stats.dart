import '../../../core/database/ai_sessions_database.dart';
import 'reply_stats.dart';

abstract final class TurnStatus {
  static const running = 'running';
  static const complete = 'complete';
  static const stopped = 'stopped';
  static const contextLimit = 'context_limit';
  static const failed = 'failed';
}

abstract final class EndReason {
  static const unloaded = 'unloaded';
  static const backgrounded = 'backgrounded';
  static const switched = 'switched';
  static const loadFailed = 'load_failed';
  static const interrupted = 'interrupted';
  static const newChat = 'new_chat';
}

class SessionRecord {
  const SessionRecord(this.session, this.turns);

  final AiSession session;
  final List<AiTurn> turns;

  SessionStats get stats => SessionStats.of(this);
}

/// Everything derived from stored raw values; nothing here is saved.
class SessionStats {
  const SessionStats({
    required this.turnCount,
    required this.totalInputTokens,
    required this.totalOutputTokens,
    this.averageTokensPerSecond,
    this.bestTokensPerSecond,
    this.averageFirstTokenMs,
    this.highestContextFill,
    this.duration,
    this.memoryPeakBytes,
  });

  final int turnCount;
  final int totalInputTokens;
  final int totalOutputTokens;
  final double? averageTokensPerSecond;
  final double? bestTokensPerSecond;
  final double? averageFirstTokenMs;
  final double? highestContextFill;
  final Duration? duration;
  final int? memoryPeakBytes;

  factory SessionStats.of(SessionRecord record) {
    final turns = record.turns;
    final rates = [for (final turn in turns) ?turnTokensPerSecond(turn)];
    final firsts = [
      for (final turn in turns)
        if (turn.ttftMs != null) turn.ttftMs!,
    ];
    final fills = [
      for (final turn in turns)
        ?contextFill(turn, record.session.contextTokens),
    ];
    final peaks = [
      for (final turn in turns)
        if (turn.memoryPeakBytes != null) turn.memoryPeakBytes!,
    ];
    final ended = record.session.endedAt;
    return SessionStats(
      turnCount: turns.length,
      totalInputTokens: turns.fold(0, (sum, t) => sum + (t.inputTokens ?? 0)),
      totalOutputTokens: turns.fold(0, (sum, t) => sum + (t.outputTokens ?? 0)),
      averageTokensPerSecond: _mean(rates),
      bestTokensPerSecond: rates.isEmpty
          ? null
          : rates.reduce((a, b) => a > b ? a : b),
      averageFirstTokenMs: _mean(firsts.map((v) => v.toDouble()).toList()),
      highestContextFill: fills.isEmpty
          ? null
          : fills.reduce((a, b) => a > b ? a : b),
      duration: ended?.difference(record.session.startedAt),
      memoryPeakBytes: peaks.isEmpty
          ? null
          : peaks.reduce((a, b) => a > b ? a : b),
    );
  }

  static double? _mean(List<double> values) =>
      values.isEmpty ? null : values.reduce((a, b) => a + b) / values.length;
}

/// Output tokens only, over the time after the first token.
double? turnTokensPerSecond(AiTurn turn) {
  final tokens = turn.outputTokens;
  final first = turn.ttftMs;
  final total = turn.durationMs;
  if (tokens == null || first == null || total == null) return null;
  return ReplyStats.decodeRate(
    tokens: tokens,
    decode: Duration(milliseconds: total - first),
  );
}

/// The share of the context one request took: its input and its reply as
/// the engine counted them. A rebuild replays the history as input, so this
/// is the window of that turn, not a running total over the chat.
double? contextFill(AiTurn turn, int contextTokens) {
  final input = turn.inputTokens;
  final output = turn.outputTokens;
  if (contextTokens <= 0 || input == null || output == null) return null;
  return (input + output) / contextTokens;
}
