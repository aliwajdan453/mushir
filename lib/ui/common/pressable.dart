import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:movies_app/ui/theme.dart';

/// Tap target with a subtle press scale and a button semantics role.
class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.onTap,
    required this.child,
    required this.semanticLabel,
    this.selected,
    this.haptic = false,
    this.pressedScale = 0.97,
  });

  final VoidCallback? onTap;
  final Widget child;
  final String semanticLabel;
  final bool? selected;
  final bool haptic;
  final double pressedScale;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  void _set(bool value) {
    if (_down != value) setState(() => _down = value);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    return Semantics(
      button: true,
      enabled: enabled,
      selected: widget.selected,
      label: widget.semanticLabel,
      excludeSemantics: true,
      onTap: widget.onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => _set(true) : null,
        onTapUp: enabled ? (_) => _set(false) : null,
        onTapCancel: enabled ? () => _set(false) : null,
        onTap: enabled
            ? () {
                if (widget.haptic) HapticFeedback.selectionClick();
                widget.onTap!();
              }
            : null,
        child: AnimatedScale(
          scale: _down ? widget.pressedScale : 1,
          duration: AppMotion.of(context, const Duration(milliseconds: 90)),
          curve: Curves.easeOut,
          child: widget.child,
        ),
      ),
    );
  }
}
