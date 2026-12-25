import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../foundations/platform_widget.dart';
import 'spring_press.dart';

class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.onTap,
    required this.child,
    required this.semanticLabel,
    this.selected,
    this.haptic = false,
    this.pressedScale = 0.97,
    this.inkRadius,
  });

  final VoidCallback? onTap;
  final Widget child;
  final String semanticLabel;
  final bool? selected;
  final bool haptic;
  final double pressedScale;

  /// Android only: when set, a ripple with this shape paints above the child.
  final BorderRadius? inkRadius;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable>
    with SingleTickerProviderStateMixin, SpringScaleState<Pressable> {
  @override
  double get pressedScale => widget.pressedScale;

  void _tap() {
    if (widget.haptic) HapticFeedback.selectionClick();
    widget.onTap!();
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    final inkRadius = widget.inkRadius;
    final useInk = inkRadius != null && !context.isCupertino;
    return Semantics(
      button: true,
      enabled: enabled,
      selected: widget.selected,
      label: widget.semanticLabel,
      excludeSemantics: true,
      onTap: widget.onTap,
      child: ScaleTransition(
        scale: scale,
        child: useInk
            ? _InkOverlay(
                radius: inkRadius,
                onTap: enabled ? _tap : null,
                onDown: pressDown,
                onRelease: pressUp,
                child: widget.child,
              )
            : GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: enabled ? (_) => pressDown() : null,
                onTapUp: enabled ? (_) => pressUp() : null,
                onTapCancel: enabled ? pressUp : null,
                onTap: enabled ? _tap : null,
                child: widget.child,
              ),
      ),
    );
  }
}

class _InkOverlay extends StatelessWidget {
  const _InkOverlay({
    required this.radius,
    required this.onTap,
    required this.onDown,
    required this.onRelease,
    required this.child,
  });

  final BorderRadius radius;
  final VoidCallback? onTap;
  final VoidCallback onDown;
  final VoidCallback onRelease;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.passthrough,
      children: [
        child,
        Positioned.fill(
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: radius,
              excludeFromSemantics: true,
              onTap: onTap,
              onTapDown: onTap == null ? null : (_) => onDown(),
              onTapUp: onTap == null ? null : (_) => onRelease(),
              onTapCancel: onTap == null ? null : onRelease,
            ),
          ),
        ),
      ],
    );
  }
}
