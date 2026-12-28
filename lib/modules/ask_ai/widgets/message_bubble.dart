import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/components/app_text_button.dart';
import '../../../core/design_system/foundations/app_colors.dart';
import '../../../core/design_system/foundations/app_motion.dart';
import '../../../core/design_system/foundations/app_space.dart';
import '../../../core/design_system/foundations/app_springs.dart';
import '../../../core/design_system/foundations/app_text.dart';
import '../models/chat_message.dart';
import 'action_line.dart';
import 'reply_body.dart';

/// One side of the conversation. User bubbles sit right in ink, replies left.
class MessageBubble extends StatelessWidget {
  const MessageBubble({super.key, required this.fromUser, required this.child});

  final bool fromUser;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final alignment = fromUser ? Alignment.centerRight : Alignment.centerLeft;
    return Align(
      alignment: alignment,
      child: FractionallySizedBox(
        widthFactor: 0.85,
        alignment: alignment,
        child: Semantics(
          label: fromUser ? 'You asked' : 'Model replied',
          container: true,
          child: Align(
            alignment: alignment,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: fromUser ? AppColors.ink : AppColors.surface,
                borderRadius: BorderRadius.circular(AppRadius.card),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpace.s16,
                  vertical: AppSpace.s12,
                ),
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A settled message with its plain note. The same widget draws saved chats.
class ChatMessageView extends StatelessWidget {
  const ChatMessageView({
    super.key,
    required this.message,
    this.onRetry,
    this.onNewChat,
    this.scope,
  });

  final ChatMessage message;

  /// Tells this message's hero tags from other messages'; defaults to its id.
  final Object? scope;
  final VoidCallback? onRetry;
  final VoidCallback? onNewChat;

  @override
  Widget build(BuildContext context) {
    final note = message.noteText;
    final failed = message.ending == MessageEnding.failed;
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.page,
        vertical: AppSpace.s4,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ActionLines(actions: message.actions),
          if (message.text.isNotEmpty)
            if (message.fromUser)
              MessageBubble(
                fromUser: true,
                child: SelectionArea(
                  child: Text(
                    message.text,
                    style: AppText.body.copyWith(color: AppColors.onDark),
                  ),
                ),
              )
            else
              ReplyBody(
                text: message.text,
                kind: message.kind,
                candidates: message.candidates,
                scope: scope ?? message.id,
              ),
          if (note != null)
            Padding(
              padding: EdgeInsets.only(
                top: message.text.isEmpty ? 0 : AppSpace.s4,
                left: AppSpace.s4,
              ),
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Semantics(
                    label: 'Model status: $note',
                    excludeSemantics: true,
                    child: Text(
                      note,
                      style: failed
                          ? AppText.callout.copyWith(color: AppColors.danger)
                          : AppText.footnote,
                    ),
                  ),
                  if (failed && onRetry != null)
                    AppTextButton(
                      key: const ValueKey('chat-retry'),
                      label: 'Retry',
                      emphasized: true,
                      onPressed: onRetry,
                    ),
                  if (message.ending == MessageEnding.full && onNewChat != null)
                    AppTextButton(
                      key: const ValueKey('chat-full-new'),
                      label: 'New chat',
                      emphasized: true,
                      onPressed: onNewChat,
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// A short spring from the composer side; a plain fade for reduced motion.
class ChatEntrance extends StatefulWidget {
  const ChatEntrance({super.key, required this.animate, required this.child});

  final bool animate;
  final Widget child;

  @override
  State<ChatEntrance> createState() => _ChatEntranceState();
}

class _ChatEntranceState extends State<ChatEntrance>
    with SingleTickerProviderStateMixin {
  late final _progress = AnimationController.unbounded(
    vsync: this,
    value: widget.animate ? 0 : 1,
  );
  var _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started || !widget.animate) return;
    _started = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _progress.animateTo(1, duration: AppMotion.quick);
    } else {
      _progress.animateWith(SpringSimulation(AppSprings.settle, 0, 1, 0));
    }
  }

  @override
  void dispose() {
    _progress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.animate && _progress.value >= 1) return widget.child;
    final reduce = MediaQuery.disableAnimationsOf(context);
    return FadeTransition(
      opacity: _progress.drive(const _Clamp()),
      child: reduce
          ? widget.child
          : AnimatedBuilder(
              animation: _progress,
              child: widget.child,
              builder: (context, child) => Transform.translate(
                offset: Offset(0, AppSpace.s24 * (1 - _progress.value)),
                child: child,
              ),
            ),
    );
  }
}

class _Clamp extends Animatable<double> {
  const _Clamp();

  @override
  double transform(double t) => t.clamp(0.0, 1.0);
}
