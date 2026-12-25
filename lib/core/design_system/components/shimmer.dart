import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart';

import '../foundations/app_colors.dart';
import '../foundations/app_motion.dart';

/// Loading placeholder that fills its parent; still when motion is reduced.
class Shimmer extends StatefulWidget {
  const Shimmer({super.key});

  @override
  State<Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<Shimmer> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: AppMotion.shimmer,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return const SizedBox.expand(child: ColoredBox(color: AppColors.fill));
    }
    return RepaintBoundary(
      child: SizedBox.expand(
        child: CustomPaint(painter: _ShimmerPainter(_controller)),
      ),
    );
  }
}

/// Repaints from the controller alone, so the sweep never rebuilds a widget.
class _ShimmerPainter extends CustomPainter {
  _ShimmerPainter(this._controller) : super(repaint: _controller);

  final Animation<double> _controller;

  @override
  void paint(Canvas canvas, Size size) {
    final t = _controller.value * 3 - 1;
    final rect = Offset.zero & size;
    final gradient = LinearGradient(
      begin: Alignment(t - 1, 0),
      end: Alignment(t + 1, 0),
      colors: const [AppColors.fill, AppColors.canvas, AppColors.fill],
      stops: const [0.25, 0.5, 0.75],
    );
    canvas.drawRect(rect, Paint()..shader = gradient.createShader(rect));
  }

  @override
  bool shouldRepaint(_ShimmerPainter oldDelegate) =>
      oldDelegate._controller != _controller;
}
