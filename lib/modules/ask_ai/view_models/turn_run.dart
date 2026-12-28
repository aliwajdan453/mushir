import 'dart:async';

import '../models/llm_types.dart';
import '../models/reply_parts.dart' show withoutToolText;
import '../models/turn_clock.dart';
import '../repo/llm_runtime.dart';
import 'ask_ai_live.dart';

const _rateEvery = Duration(milliseconds: 300);

/// One reply being streamed, over one or more passes of the model, and what
/// it has produced so far.
class TurnRun {
  TurnRun({
    required this.session,
    required this.live,
    required this.rate,
    required this.alive,
    required this.onToolCall,
    this.giveUp,
    this.hold = false,
  });

  final LlmSession session;
  final AskAiReply live;
  final AskAiRate rate;

  /// False once the work is stale and must not write.
  final bool Function() alive;

  final LlmToolHandler onToolCall;
  final bool Function()? giveUp;

  /// True while the text must not reach the screen; a call to a function
  /// ends it.
  bool hold;

  final reply = StringBuffer();

  /// The reply as the user sees it.
  String get text => withoutToolText(reply.toString());

  final clock = TurnClock();
  int? inputTokens;
  int? outputTokens;

  /// The model hit the call cap and gave no answer.
  var limitHit = false;

  // Cancelled by halt.
  // ignore: cancel_subscriptions
  StreamSubscription<LlmEvent>? _subscription;
  Completer<void>? _done;
  Duration? _lastRate;

  /// Sends [message] and waits for the answer, or for [halt]. Throws what the
  /// stream reports.
  Future<void> pass(
    String message, {
    String? remember,
    String Function(String reply)? rememberReply,
  }) async {
    final done = _done = Completer<void>();
    _subscription = session
        .send(
          message,
          onToolCall: onToolCall,
          giveUp: giveUp,
          remember: remember,
          rememberReply: rememberReply,
        )
        .listen(
          _handle,
          onError: (Object error) {
            if (!done.isCompleted) done.completeError(error);
          },
          onDone: () {
            if (!done.isCompleted) done.complete();
          },
          cancelOnError: true,
        );
    try {
      await done.future;
    } finally {
      _subscription = null;
      _done = null;
      _addTokens();
    }
  }

  void _addTokens() {
    final input = session.lastInputTokens;
    final output = session.lastOutputTokens;
    if (input != null) inputTokens = (inputTokens ?? 0) + input;
    if (output != null) outputTokens = (outputTokens ?? 0) + output;
  }

  Future<void> halt() async {
    final subscription = _subscription;
    _subscription = null;
    final done = _done;
    if (done != null && !done.isCompleted) done.complete();
    await subscription?.cancel();
  }

  /// Throws the text away; it was not the answer.
  void discard() {
    reply.clear();
    clock.discard();
    if (alive()) live.write('');
  }

  void _handle(LlmEvent event) {
    switch (event) {
      case LlmText(:final text):
        _text(text);
      case LlmDiscardText():
        discard();
        hold = false;
      case LlmToolLimit():
        limitHit = true;
      case LlmToolStarted():
        hold = false;
      case LlmToolFinished():
        break;
    }
  }

  void _text(String chunk) {
    clock.chunk();
    reply.write(chunk);
    if (!alive() || hold) return;
    live.write(text);
    final now = clock.elapsed;
    final last = _lastRate;
    if (last != null && now - last < _rateEvery) return;
    final speed = clock.liveRate;
    if (speed == null) return;
    _lastRate = now;
    rate.write(RateReading(speed, approximate: true));
  }
}
