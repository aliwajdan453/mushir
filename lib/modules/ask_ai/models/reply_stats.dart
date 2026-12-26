class ReplyStats {
  const ReplyStats({
    required this.outputTokens,
    required this.estimated,
    this.timeToFirstToken,
    this.tokensPerSecond,
  });

  final Duration? timeToFirstToken;
  final double? tokensPerSecond;
  final int outputTokens;
  final bool estimated;

  /// Decode speed counts output tokens only, over the time after the first one.
  factory ReplyStats.measure({
    required Duration? timeToFirstToken,
    required Duration total,
    required int chunks,
    int? reportedTokens,
  }) {
    final reported = reportedTokens != null && reportedTokens > 0;
    final tokens = reported ? reportedTokens : chunks;
    final decode = timeToFirstToken == null ? null : total - timeToFirstToken;
    return ReplyStats(
      timeToFirstToken: timeToFirstToken,
      tokensPerSecond: decode == null
          ? null
          : decodeRate(tokens: tokens, decode: decode),
      outputTokens: tokens,
      estimated: !reported,
    );
  }

  /// The first token ends the wait, so only the tokens after it are timed.
  static double? decodeRate({required int tokens, required Duration decode}) {
    if (tokens <= 1 || decode.inMicroseconds <= 0) return null;
    return (tokens - 1) /
        (decode.inMicroseconds / Duration.microsecondsPerSecond);
  }
}
