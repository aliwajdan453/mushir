import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

import '../foundations/app_springs.dart';

/// Spring-driven scale shared by Pressable and SpringPress.
mixin SpringScaleState<T extends StatefulWidget>
    on State<T>, SingleTickerProviderStateMixin<T> {
  late final AnimationController scale = AnimationController.unbounded(
    value: 1,
    vsync: this,
  );

  double get pressedScale;

  void springTo(double target) {
    if (pressedScale == 1 || MediaQuery.disableAnimationsOf(context)) return;
    scale.animateWith(
      SpringSimulation(
        AppSprings.pressOf(context),
        scale.value,
        target,
        scale.velocity,
      ),
    );
  }

  void pressDown() => springTo(pressedScale);

  void pressUp() => springTo(1);

  @override
  void dispose() {
    scale.dispose();
    super.dispose();
  }
}

/// Scales its child while a pointer is down; never joins the gesture arena.
class SpringPress extends StatefulWidget {
  const SpringPress({
    super.key,
    required this.child,
    this.enabled = true,
    this.scale = 0.97,
  });

  final Widget child;
  final bool enabled;
  final double scale;

  @override
  State<SpringPress> createState() => _SpringPressState();
}

class _SpringPressState extends State<SpringPress>
    with SingleTickerProviderStateMixin, SpringScaleState<SpringPress> {
  @override
  double get pressedScale => widget.scale;

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: widget.enabled ? (_) => pressDown() : null,
      onPointerUp: (_) => pressUp(),
      onPointerCancel: (_) => pressUp(),
      child: ScaleTransition(scale: scale, child: widget.child),
    );
  }
}
