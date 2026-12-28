import 'text_cut.dart';

/// One user message and the reply the chat keeps for it.
class ChatExchange {
  const ChatExchange(this.user, this.reply);

  final String user;
  final String reply;
}

/// What an engine chat is rebuilt from. A turn that used a tool keeps only the
/// request and a short reply, so results do not fill the window.
class ChatMemory {
  static const keptExchanges = 6;
  static const userChars = 300;
  static const replyChars = 400;

  final _exchanges = <ChatExchange>[];
  var _rebuild = false;
  var _lastKept = false;

  /// The last [keptExchanges] exchanges, long messages shortened; the first
  /// message is always the user's.
  List<ChatExchange> get replay {
    final from = _exchanges.length > keptExchanges
        ? _exchanges.length - keptExchanges
        : 0;
    return [
      for (final e in _exchanges.sublist(from))
        ChatExchange(
          cutAtWord(e.user, userChars),
          cutAtWord(e.reply, replyChars),
        ),
    ];
  }

  /// The history to rebuild the chat from before this send, or null when the
  /// chat can go on as it is.
  List<ChatExchange>? takeRebuild() {
    if (!_rebuild) return null;
    _rebuild = false;
    return replay;
  }

  /// The engine chat holds something the history does not.
  void markRebuild() => _rebuild = true;

  /// Records a send. A tool turn, or one with [remember], keeps the short
  /// form and asks for a rebuild.
  void finishSend({
    required String text,
    required String reply,
    required bool usedTool,
    String? remember,
    String Function(String reply)? rememberReply,
  }) {
    _lastKept = false;
    if (reply.isNotEmpty) {
      _exchanges.add(
        ChatExchange(remember ?? text, rememberReply?.call(reply) ?? reply),
      );
      _lastKept = true;
    }
    if (usedTool || remember != null) _rebuild = true;
  }

  /// Drops the last send's exchange, when it kept one, and asks for a rebuild.
  void forgetLast() {
    if (_lastKept && _exchanges.isNotEmpty) _exchanges.removeLast();
    _lastKept = false;
    _rebuild = true;
  }

  void clear() {
    _exchanges.clear();
    _rebuild = false;
    _lastKept = false;
  }
}
