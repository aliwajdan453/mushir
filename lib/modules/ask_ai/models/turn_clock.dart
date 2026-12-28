import 'reply_stats.dart';

/// Times the visible answer of one turn, which can take several passes: text
/// written before a call is discarded and not timed.
class TurnClock {
  final _watch = Stopwatch();
  Duration? _first;
  var _chunks = 0;
  var _discarded = false;

  void start() => _watch.start();

  Duration get elapsed => _watch.elapsed;

  /// From the start to the first chunk of the answer that stayed.
  Duration? get firstToken => _first;

  /// Chunks of the answer that stayed.
  int get chunks => _chunks;

  /// True once text was discarded, so the speed is counted from chunks.
  bool get approximate => _discarded;

  void chunk() {
    _chunks++;
    _first ??= _watch.elapsed;
  }

  void discard() {
    _chunks = 0;
    _first = null;
    _discarded = true;
  }

  /// Tokens per second of the answer so far; null until it can be told.
  double? get liveRate {
    final first = _first;
    if (first == null) return null;
    return ReplyStats.decodeRate(tokens: _chunks, decode: elapsed - first);
  }

  /// Null when no answer text stayed. [reportedTokens] counts all passes; the
  /// speed uses only the answer's chunks when text was discarded.
  ReplyStats? stats({int? reportedTokens}) {
    if (_chunks == 0) return null;
    if (!_discarded) {
      return ReplyStats.measure(
        timeToFirstToken: _first,
        total: elapsed,
        chunks: _chunks,
        reportedTokens: reportedTokens,
      );
    }
    final first = _first;
    final reported = reportedTokens != null && reportedTokens > 0;
    return ReplyStats(
      timeToFirstToken: first,
      tokensPerSecond: first == null
          ? null
          : ReplyStats.decodeRate(tokens: _chunks, decode: elapsed - first),
      outputTokens: reported ? reportedTokens : _chunks,
      estimated: !reported,
    );
  }
}
