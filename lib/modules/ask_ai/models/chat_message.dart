import 'ai_action.dart';
import 'title_ref.dart';

enum MessageEnding { complete, stopped, failed, full }

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.fromUser,
    required this.text,
    this.ending = MessageEnding.complete,
    this.note,
    this.kind = 'any',
    this.candidates = const [],
    this.actions = const [],
  });

  final int id;
  final bool fromUser;
  final String text;
  final MessageEnding ending;

  /// 'movie', 'tv' or 'any': what the turn asked for.
  final String kind;

  /// The titles the model was offered for this turn.
  final List<TitleRef> candidates;

  /// What the model did while it answered, in order.
  final List<AiAction> actions;

  /// Replaces the default note for [ending].
  final String? note;

  String? get noteText =>
      note ??
      switch (ending) {
        MessageEnding.complete => null,
        MessageEnding.stopped => 'Stopped',
        MessageEnding.failed => 'The reply failed.',
        MessageEnding.full => 'This chat is full',
      };
}
