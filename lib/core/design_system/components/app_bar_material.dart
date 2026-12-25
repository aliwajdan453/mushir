import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import '../foundations/app_colors.dart';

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
