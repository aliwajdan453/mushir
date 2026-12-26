import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/foundations/app_colors.dart';
import '../../../core/design_system/foundations/app_motion.dart';
import '../../../core/design_system/foundations/app_space.dart';
import '../../../core/design_system/foundations/app_springs.dart';
import '../../../core/design_system/foundations/app_text.dart';

/// A calm "working" label where a reply will appear, with optional progress.
class ThinkingIndicator extends StatefulWidget {
  const ThinkingIndicator({super.key, this.label = 'Thinking', this.progress});

  final String label;

  /// 0..1; null shows the label alone.
  final double? progress;

  @override
  State<ThinkingIndicator> createState() => _ThinkingIndicatorState();
}

class _ThinkingIndicatorState extends State<ThinkingIndicator>
    with TickerProviderStateMixin {
  late final AnimationController _sweep = AnimationController(
    vsync: this,
    duration: AppMotion.thinkingSweep,
  );
  late final AnimationController _bar = AnimationController.unbounded(
    vsync: this,
    value: _clamp(widget.progress ?? 0),
  );
  bool _reduced = false;

  static double _clamp(double v) => v.isNaN ? 0 : v.clamp(0.0, 1.0);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = MediaQuery.disableAnimationsOf(context);
    if (_reduced) {
      _sweep.stop();
      _bar.stop();
      _bar.value = _clamp(widget.progress ?? 0);
    } else if (!_sweep.isAnimating) {
      _sweep.repeat();
    }
  }

  @override
  void didUpdateWidget(ThinkingIndicator oldWidget) {
    super.didUpdateWidget(oldWidget);
    final target = _clamp(widget.progress ?? 0);
    if (widget.progress == oldWidget.progress) return;
    if (_reduced || oldWidget.progress == null) {
      _bar.stop();
      _bar.value = target;
    } else {
      _bar.animateWith(
        SpringSimulation(AppSprings.settle, _bar.value, target, _bar.velocity),
      );
    }
  }

  @override
  void dispose() {
    _sweep.dispose();
    _bar.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final progress = widget.progress;
    final fade = _reduced ? AppMotion.quick : AppMotion.medium;
    final label = AnimatedSwitcher(
      duration: fade,
      switchInCurve: AppMotion.curve,
      switchOutCurve: AppMotion.curve,
      layoutBuilder: (current, previous) => Stack(
        alignment: AlignmentDirectional.centerStart,
        children: [...previous, ?current],
      ),
      child: _Label(
        key: ValueKey(widget.label),
        text: widget.label,
        sweep: _reduced ? null : _sweep,
      ),
    );

    return Semantics(
      container: true,
      liveRegion: true,
      label: widget.label,
      child: ExcludeSemantics(
        child: RepaintBoundary(
          child: progress == null
              ? label
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Expanded(child: label),
                        Padding(
                          padding: const EdgeInsetsDirectional.only(
                            start: AppSpace.s12,
                          ),
                          child: Text(
                            '${(_clamp(progress) * 100).round()}%',
                            style: AppText.footnote.copyWith(
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpace.s8),
                    SizedBox(
                      height: AppSpace.s4,
                      child: CustomPaint(painter: _BarPainter(_bar)),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label({super.key, required this.text, required this.sweep});

  final String text;
  final Animation<double>? sweep;

  @override
  Widget build(BuildContext context) {
    final word = Text(text, style: AppText.callout);
    final sweep = this.sweep;
    if (sweep == null) {
      return Text(
        text,
        style: AppText.callout.copyWith(color: AppColors.textSecondary),
      );
    }
    return AnimatedBuilder(
      animation: sweep,
      child: word,
      builder: (context, child) => ShaderMask(
        blendMode: BlendMode.srcIn,
        shaderCallback: (bounds) =>
            const LinearGradient(
              colors: [
                AppColors.textSecondary,
                AppColors.ink,
                AppColors.textSecondary,
              ],
              stops: [0.4, 0.5, 0.6],
            ).createShader(
              bounds.shift(Offset(bounds.width * (sweep.value * 2 - 1), 0)),
            ),
        child: child,
      ),
    );
  }
}

class _BarPainter extends CustomPainter {
  _BarPainter(this._value) : super(repaint: _value);

  final Animation<double> _value;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = Radius.circular(size.height / 2);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, radius),
      Paint()..color = AppColors.fill,
    );
    final width = size.width * _value.value.clamp(0.0, 1.0);
    if (width <= 0) return;
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(0, 0, width, size.height), radius),
      Paint()..color = AppColors.ink,
    );
  }

  @override
  bool shouldRepaint(_BarPainter old) => old._value != _value;
}
