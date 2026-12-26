import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/foundations/app_motion.dart';
import '../../../core/design_system/foundations/app_space.dart';
import '../models/title_ref.dart';
import '../view_models/ask_ai_live.dart';
import 'message_bubble.dart';
import 'reply_body.dart';
import 'thinking_indicator.dart';

/// The reply being written; it alone rebuilds for every token.
class StreamingReply extends ConsumerWidget {
  const StreamingReply({
    super.key,
    required this.kind,
    required this.scope,
    required this.candidates,
  });

  final String kind;
  final List<TitleRef> candidates;
  final Object scope;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = ref.watch(askAiReplyProvider);
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.page,
        vertical: AppSpace.s4,
      ),
      child: AnimatedSwitcher(
        duration: AppMotion.of(context, AppMotion.quick),
        child: text.isEmpty
            ? const MessageBubble(
                key: ValueKey('thinking'),
                fromUser: false,
                child: ThinkingIndicator(),
              )
            : ExcludeSemantics(
                key: const ValueKey('streaming'),
                child: ReplyBody(
                  text: text,
                  kind: kind,
                  scope: scope,
                  candidates: candidates,
                  streaming: true,
                ),
              ),
      ),
    );
  }
}
