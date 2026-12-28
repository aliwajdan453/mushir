import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import '../foundations/app_colors.dart';
import '../foundations/app_space.dart';

final _blur = ImageFilter.blur(sigmaX: 20, sigmaY: 20);

/// Translucent blurred bar surface; opaque canvas under high contrast.
class BarBlur extends StatelessWidget {
  const BarBlur({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.highContrastOf(context)) {
      return ColoredBox(color: AppColors.canvas, child: child);
    }
    return ClipRect(
      child: BackdropFilter(
        filter: _blur,
        child: ColoredBox(color: AppColors.barBackground, child: child),
      ),
    );
  }
}

/// Hairline under (or over) a bar.
class BarHairline extends StatelessWidget {
  const BarHairline({super.key, required this.child, this.top = false});

  final Widget child;
  final bool top;

  @override
  Widget build(BuildContext context) {
    const side = BorderSide(color: AppColors.hairline, width: 0.5);
    return DecoratedBox(
      decoration: BoxDecoration(
        border: top ? const Border(top: side) : const Border(bottom: side),
      ),
      child: child,
    );
  }
}

/// Which edge of a bar a control sits on; text buttons put their glyphs on it.
class BarEdge extends InheritedWidget {
  const BarEdge({super.key, required this.alignment, required super.child});

  final AlignmentGeometry alignment;

  static AlignmentGeometry? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<BarEdge>()?.alignment;

  @override
  bool updateShouldNotify(BarEdge old) => alignment != old.alignment;
}

/// Trailing bar controls, spaced apart, whose visible end edge is the box edge.
class BarActions extends StatelessWidget {
  const BarActions(this.actions, {super.key});

  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => BarEdge(
    alignment: Alignment.centerRight,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      spacing: AppSpace.s8,
      children: actions,
    ),
  );
}
