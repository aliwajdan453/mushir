import 'package:riverpod_annotation/riverpod_annotation.dart';

part '../../../generated/modules/ask_ai/view_models/ask_ai_live.g.dart';

/// The reply being streamed; kept apart so only its bubble rebuilds per token.
@riverpod
class AskAiReply extends _$AskAiReply {
  @override
  String build() => '';

  void write(String text) => state = text;
}

class RateReading {
  const RateReading(this.perSecond, {required this.approximate});

  final double perSecond;
  final bool approximate;

  String get label =>
      '${approximate ? '~' : ''}${perSecond.toStringAsFixed(1)} tokens/s';

  @override
  bool operator ==(Object other) =>
      other is RateReading &&
      other.perSecond == perSecond &&
      other.approximate == approximate;

  @override
  int get hashCode => Object.hash(perSecond, approximate);
}

/// Tokens per second of the running or last reply; null before any reply.
@riverpod
class AskAiRate extends _$AskAiRate {
  @override
  RateReading? build() => null;

  void write(RateReading? reading) => state = reading;
}
