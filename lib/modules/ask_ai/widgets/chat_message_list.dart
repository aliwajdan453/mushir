import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/components/app_circle_button.dart';
import '../../../core/design_system/foundations/app_icons.dart';
import '../../../core/design_system/foundations/app_motion.dart';
import '../../../core/design_system/foundations/app_space.dart';
import '../models/chat_message.dart';
import 'ask_ai_reply.dart';
import 'message_bubble.dart';

const _bottomSlack = 48.0;
const _announceChars = 300;

/// The conversation. It follows new text only while the reader is at the bottom.
class ChatMessageList extends StatefulWidget {
  const ChatMessageList({
    super.key,
    required this.messages,
    required this.replying,
    required this.onRetry,
    required this.onNewChat,
  });

  final List<ChatMessage> messages;
  final bool replying;
  final VoidCallback onRetry;
  final VoidCallback onNewChat;

  @override
  State<ChatMessageList> createState() => _ChatMessageListState();
}

class _ChatMessageListState extends State<ChatMessageList> {
  final _controller = ScrollController();
  final _showJump = ValueNotifier(false);
  late var _settled = widget.messages.length;
  var _follow = true;
  double? _end;

  @override
  void initState() {
    super.initState();
    _toBottom();
  }

  @override
  void didUpdateWidget(ChatMessageList old) {
    super.didUpdateWidget(old);
    final count = widget.messages.length;
    if (count < old.messages.length) _settled = count;
    final sent = count > old.messages.length && widget.messages.last.fromUser;
    if (sent || (widget.replying && !old.replying)) {
      _setFollow(true);
      _toBottom(animate: true);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _settled = count);
  }

  @override
  void dispose() {
    _controller.dispose();
    _showJump.dispose();
    super.dispose();
  }

  void _setFollow(bool value) {
    _follow = value;
    _showJump.value = !value;
  }

  void _toBottom({bool animate = false}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_controller.hasClients) return;
      final end = _controller.position.maxScrollExtent;
      if (animate && !MediaQuery.disableAnimationsOf(context)) {
        _controller.animateTo(
          end,
          duration: AppMotion.medium,
          curve: AppMotion.curve,
        );
      } else {
        _controller.jumpTo(end);
      }
    });
  }

  void _jumpToLatest() {
    _setFollow(true);
    _toBottom(animate: true);
  }

  // Every scrolled frame reports metrics; only a new end means new content.
  void _onMetrics(double end) {
    if (end == _end) return;
    _end = end;
    final byUser =
        _controller.position.userScrollDirection != ScrollDirection.idle;
    if (_follow && !byUser) _controller.jumpTo(end);
  }

  bool _onNotification(Notification notification) {
    if (notification is ScrollMetricsNotification && notification.depth == 0) {
      _onMetrics(notification.metrics.maxScrollExtent);
    } else if (notification is ScrollNotification && notification.depth == 0) {
      final byUser =
          notification is UserScrollNotification ||
          notification is ScrollEndNotification ||
          (notification is ScrollUpdateNotification &&
              notification.dragDetails != null);
      if (byUser) {
        _setFollow(notification.metrics.extentAfter < _bottomSlack);
      }
    }
    return false;
  }

  String? get _announcement {
    if (widget.replying || widget.messages.isEmpty) return null;
    final last = widget.messages.last;
    if (last.fromUser || last.text.isEmpty) return null;
    return last.text.length > _announceChars
        ? last.text.substring(0, _announceChars)
        : last.text;
  }

  @override
  Widget build(BuildContext context) {
    final messages = widget.messages;
    final extra = widget.replying ? 1 : 0;
    final announcement = _announcement;
    return Stack(
      children: [
        NotificationListener<Notification>(
          onNotification: _onNotification,
          child: ListView.builder(
            controller: _controller,
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.symmetric(vertical: AppSpace.s8),
            itemCount: messages.length + extra,
            itemBuilder: (context, i) {
              if (i >= messages.length) {
                return ChatEntrance(
                  key: ValueKey('msg-${messages.length}'),
                  animate: true,
                  child: StreamingReply(
                    kind: messages.isEmpty ? 'any' : messages.last.kind,
                    scope: 'live-${messages.length}',
                    candidates: messages.isEmpty
                        ? const []
                        : messages.last.candidates,
                  ),
                );
              }
              final message = messages[i];
              final last = i == messages.length - 1;
              return ChatEntrance(
                key: ValueKey('msg-${message.id}'),
                animate: i >= _settled,
                child: ChatMessageView(
                  message: message,
                  onRetry: last ? widget.onRetry : null,
                  onNewChat: last ? widget.onNewChat : null,
                ),
              );
            },
          ),
        ),
        if (announcement != null)
          Semantics(
            liveRegion: true,
            label: 'Reply finished. $announcement',
            child: const SizedBox.shrink(),
          ),
        Positioned(
          left: 0,
          right: 0,
          bottom: AppSpace.s8,
          child: Center(
            child: ValueListenableBuilder<bool>(
              valueListenable: _showJump,
              builder: (context, show, _) => AnimatedSwitcher(
                duration: AppMotion.of(context, AppMotion.quick),
                child: show
                    ? AppCircleButton(
                        key: const ValueKey('chat-jump'),
                        icon: AppIcons.arrowDown,
                        semanticLabel: 'Jump to latest',
                        onPressed: _jumpToLatest,
                      )
                    : const SizedBox.shrink(),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
