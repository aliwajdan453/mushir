import 'package:flutter_test/flutter_test.dart';
import 'package:movies_app/core/database/ai_sessions_database.dart';
import 'package:movies_app/modules/ask_ai/models/reply_stats.dart';
import 'package:movies_app/modules/ask_ai/models/session_stats.dart';

AiTurn turn({int? input, int? output, int? ttft, int? duration, int? peak}) =>
    AiTurn(
      id: 1,
      sessionId: 1,
      createdAt: DateTime(2026),
      mediaType: 'movie',
      prompt: 'p',
      contextTitles: '[]',
      reply: '',
      status: 'complete',
      maxOutputTokens: 512,
      inputTokens: input,
      outputTokens: output,
      tokensEstimated: false,
      ttftMs: ttft,
      durationMs: duration,
      memoryPeakBytes: peak,
    );

AiSession session({DateTime? ended, int context = 1000}) => AiSession(
  id: 1,
  uid: 'u',
  startedAt: DateTime(2026),
  endedAt: ended,
  modelId: 'a',
  modelFile: 'a.bin',
  modelSizeBytes: 1,
  requestedBackend: 'gpu',
  contextTokens: context,
  platform: 'android',
  osVersion: '1',
);

void main() {
  test('tokens per second uses output tokens after the first token', () {
    final rate = turnTokensPerSecond(
      turn(input: 900, output: 21, ttft: 1000, duration: 3000),
    );
    expect(rate, 10);
  });

  test('missing or zero values give null, never a made-up number', () {
    expect(turnTokensPerSecond(turn()), isNull);
    expect(turnTokensPerSecond(turn(output: 1, ttft: 5, duration: 10)), isNull);
    expect(
      turnTokensPerSecond(turn(output: 9, ttft: 10, duration: 10)),
      isNull,
    );
    expect(contextFill(turn(input: 1, output: 1), 0), isNull);
    expect(contextFill(turn(input: 1), 100), isNull);
  });

  test('context fill is one request: its input plus its reply', () {
    expect(contextFill(turn(input: 434, output: 126), 1000), 0.56);
    expect(contextFill(turn(input: 1800, output: 200), 4000), 0.5);
  });

  test('session totals, averages and fill', () {
    final stats = SessionRecord(session(ended: DateTime(2026, 1, 1, 0, 1)), [
      turn(input: 100, output: 21, ttft: 1000, duration: 3000, peak: 5),
      turn(input: 200, output: 41, ttft: 2000, duration: 4000, peak: 9),
      turn(),
    ]).stats;
    expect(stats.turnCount, 3);
    expect(stats.totalInputTokens, 300);
    expect(stats.totalOutputTokens, 62);
    expect(stats.averageTokensPerSecond, 15);
    expect(stats.bestTokensPerSecond, 20);
    expect(stats.averageFirstTokenMs, 1500);
    expect(stats.highestContextFill, closeTo(0.241, 0.001));
    expect(stats.duration, const Duration(minutes: 1));
    expect(stats.memoryPeakBytes, 9);
  });

  test('an empty session has no averages', () {
    final stats = SessionRecord(session(), const []).stats;
    expect(stats.averageTokensPerSecond, isNull);
    expect(stats.duration, isNull);
    expect(stats.turnCount, 0);
  });

  test('live stats mark chunk counts as estimated', () {
    final live = ReplyStats.measure(
      timeToFirstToken: const Duration(seconds: 1),
      total: const Duration(seconds: 3),
      chunks: 11,
    );
    expect(live.estimated, isTrue);
    expect(live.tokensPerSecond, 5);
    final exact = ReplyStats.measure(
      timeToFirstToken: const Duration(seconds: 1),
      total: const Duration(seconds: 3),
      chunks: 11,
      reportedTokens: 21,
    );
    expect(exact.estimated, isFalse);
    expect(exact.outputTokens, 21);
  });
}
