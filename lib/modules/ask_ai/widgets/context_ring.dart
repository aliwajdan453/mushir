import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/components/app_message.dart';
import '../../../core/design_system/components/pressable.dart';
import '../../../core/design_system/foundations/app_colors.dart';
import '../../../core/design_system/foundations/app_motion.dart';
import '../../../core/design_system/foundations/app_space.dart';
import '../view_models/ask_ai.dart';

const _ringSize = 18.0;
const _stroke = 2.5;
const _warnFrom = 0.8;

String _grouped(int n) =>
    n.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');

/// A ring showing how much of the model's context window the chat uses.
class ContextRing extends ConsumerWidget {
  const ContextRing({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (:used, :window) = ref.watch(
      askAiProvider.select(
        (s) => (used: s.contextUsed, window: s.contextWindow),
      ),
    );
    final visible = used != null && window != null && window > 0;
    return AnimatedSize(
      duration: AppMotion.of(context, AppMotion.medium),
      curve: AppMotion.curve,
      alignment: Alignment.centerLeft,
      child: visible
          ? ContextRingView(used: used, window: window)
          : const SizedBox.shrink(),
    );
  }
}

class ContextRingView extends StatelessWidget {
  const ContextRingView({super.key, required this.used, required this.window});

  final int used;
  final int window;

  double get _fraction => (used / window).clamp(0.0, 1.0);

  void _showUsage(BuildContext context) => showAppMessage(
    context,
    '${_grouped(used)} of ${_grouped(window)} tokens used. Older '
    'messages are shortened, or the chat can fill up.',
    failure: false,
  );

  @override
  Widget build(BuildContext context) {
    final fraction = _fraction;
    final percent = (fraction * 100).round();
    return Pressable(
      semanticLabel: 'Context $percent percent used',
      onTap: () => _showUsage(context),
      child: SizedBox(
        width: AppSpace.minTarget,
        height: AppSpace.minTarget,
        child: Center(
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: fraction),
            duration: AppMotion.of(context, AppMotion.quick),
            curve: AppMotion.curve,
            builder: (_, value, _) => CustomPaint(
              key: const ValueKey('context-ring-paint'),
              size: const Size.square(_ringSize),
              painter: ContextRingPainter(
                fraction: value,
                color: fraction >= _warnFrom
                    ? AppColors.danger
                    : AppColors.textSecondary,
                track: AppColors.fill,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class ContextRingPainter extends CustomPainter {
  const ContextRingPainter({
    required this.fraction,
    required this.color,
    required this.track,
  });

  final double fraction;
  final Color color;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(_stroke / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, 0, math.pi * 2, false, paint..color = track);
    if (fraction <= 0) return;
    canvas.drawArc(
      rect,
      -math.pi / 2,
      math.pi * 2 * fraction,
      false,
      paint..color = color,
    );
  }

  @override
  bool shouldRepaint(ContextRingPainter old) =>
      old.fraction != fraction || old.color != color || old.track != track;
}
