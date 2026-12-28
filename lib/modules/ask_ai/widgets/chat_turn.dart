import 'package:material_ui/material_ui.dart';

import '../../../core/database/ai_sessions_database.dart';
import '../../../core/design_system/foundations/app_space.dart';
import '../../../core/design_system/foundations/app_text.dart';
import '../models/ai_action.dart';
import '../models/chat_message.dart';
import '../models/session_format.dart';
import '../models/session_stats.dart';
import '../models/title_ref.dart';
import 'message_bubble.dart';

/// What the user asked; turns saved before requests were stored have none.
String turnRequest(AiTurn turn) =>
    turn.request ?? 'Suggest 5 ${turn.mediaType == 'tv' ? 'shows' : 'movies'}';

/// Plain note for a turn that did not finish; null when it completed.
String? turnNote(AiTurn turn) => switch (turn.status) {
  TurnStatus.complete => null,
  TurnStatus.stopped => 'Stopped',
  TurnStatus.running => 'Interrupted',
  _ => turn.error ?? turnStatusLabel(turn.status),
};

MessageEnding _ending(String status) => switch (status) {
  TurnStatus.complete => MessageEnding.complete,
  TurnStatus.failed => MessageEnding.failed,
  _ => MessageEnding.stopped,
};

/// Centred time label between turns.
class ChatTimeLabel extends StatelessWidget {
  const ChatTimeLabel({super.key, required this.time});

  final DateTime time;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpace.s12),
    child: Center(child: Text(formatDateTime(time), style: AppText.caption)),
  );
}

/// One saved request and its reply, drawn like the live chat.
class ChatTurn extends StatelessWidget {
  const ChatTurn({super.key, required this.turn});

  final AiTurn turn;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      ChatMessageView(
        message: ChatMessage(id: 0, fromUser: true, text: turnRequest(turn)),
      ),
      ChatMessageView(
        scope: turn.id,
        message: ChatMessage(
          actions: AiAction.decode(turn.actions),
          id: 1,
          kind: turn.mediaType,
          candidates: TitleRef.offeredIn(turn.contextTitles),
          fromUser: false,
          text: turn.reply,
          ending: _ending(turn.status),
          note: turnNote(turn),
        ),
      ),
    ],
  );
}
