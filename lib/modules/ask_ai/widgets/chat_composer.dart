import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/components/app_text_area.dart';
import '../../../core/design_system/components/pressable.dart';
import '../../../core/design_system/foundations/app_colors.dart';
import '../../../core/design_system/foundations/app_icons.dart';
import '../../../core/design_system/foundations/app_motion.dart';
import '../../../core/design_system/foundations/app_space.dart';
import '../../../core/design_system/foundations/app_text.dart';
import '../view_models/ask_ai_live.dart';

const _maxLines = 5;

/// Text field, send or stop, and the speed line above them.
class ChatComposer extends StatefulWidget {
  const ChatComposer({
    super.key,
    required this.replying,
    required this.enabled,
    required this.onSend,
    required this.onStop,
  });

  final bool replying;
  final bool enabled;
  final ValueChanged<String> onSend;
  final VoidCallback onStop;

  @override
  State<ChatComposer> createState() => _ChatComposerState();
}

class _ChatComposerState extends State<ChatComposer> {
  final _controller = TextEditingController();
  var _blank = true;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onText);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onText() {
    final blank = _controller.text.trim().isEmpty;
    if (blank != _blank) setState(() => _blank = blank);
  }

  void _send() {
    final text = _controller.text.trim();
    if (text.isEmpty || widget.replying || !widget.enabled) return;
    unawaited(HapticFeedback.lightImpact());
    _controller.clear();
    widget.onSend(text);
  }

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.paddingOf(context).bottom;
    final canSend = !_blank && widget.enabled;
    return ColoredBox(
      color: AppColors.canvas,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpace.page,
          AppSpace.s8,
          AppSpace.page,
          inset + AppSpace.s8,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _RateLine(),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: AppTextArea(
                    key: const ValueKey('chat-field'),
                    controller: _controller,
                    semanticLabel: 'Message',
                    placeholder: widget.enabled
                        ? 'Ask about movies or shows'
                        : 'Start a new chat to continue',
                    enabled: widget.enabled,
                    minLines: 1,
                    maxLines: _maxLines,
                  ),
                ),
                const SizedBox(width: AppSpace.s8),
                _SendButton(
                  replying: widget.replying,
                  enabled: canSend,
                  onSend: _send,
                  onStop: widget.onStop,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SendButton extends StatelessWidget {
  const _SendButton({
    required this.replying,
    required this.enabled,
    required this.onSend,
    required this.onStop,
  });

  final bool replying;
  final bool enabled;
  final VoidCallback onSend;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    final active = replying || enabled;
    return Pressable(
      semanticLabel: replying ? 'Stop' : 'Send',
      onTap: replying
          ? onStop
          : enabled
          ? onSend
          : null,
      child: AnimatedContainer(
        key: const ValueKey('chat-send'),
        duration: AppMotion.of(context, AppMotion.quick),
        width: AppSpace.minTarget,
        height: AppSpace.minTarget,
        decoration: BoxDecoration(
          color: active ? AppColors.ink : AppColors.fill,
          shape: BoxShape.circle,
        ),
        child: Center(
          child: AnimatedSwitcher(
            duration: AppMotion.of(context, AppMotion.quick),
            child: AppIcon(
              replying ? AppIcons.stop : AppIcons.arrowUp,
              key: ValueKey(replying),
              size: 20,
              color: active ? AppColors.onDark : AppColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

/// Tokens per second; it always holds its height so nothing shifts.
class _RateLine extends ConsumerWidget {
  const _RateLine();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reading = ref.watch(askAiRateProvider);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.s4),
      child: AnimatedOpacity(
        opacity: reading == null ? 0 : 1,
        duration: AppMotion.of(context, AppMotion.quick),
        child: Text(
          reading?.label ?? ' ',
          key: const ValueKey('chat-rate'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppText.footnote.copyWith(
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }
}
