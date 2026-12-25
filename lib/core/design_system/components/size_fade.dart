import 'package:material_ui/material_ui.dart';

import '../foundations/app_motion.dart';

/// Grows and fades [child] in, and shrinks it away when it becomes null.
class SizeFade extends StatelessWidget {
  const SizeFade({super.key, required this.child});

  final Widget? child;

  static const _empty = SizedBox(
    width: double.infinity,
    key: ValueKey('empty'),
  );

  static Widget _transition(Widget child, Animation<double> animation) {
    return SizeTransition(
      sizeFactor: animation,
      alignment: Alignment.topCenter,
      child: FadeTransition(opacity: animation, child: child),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: AppMotion.of(context, AppMotion.medium),
      switchInCurve: AppMotion.curve,
      switchOutCurve: AppMotion.curve.flipped,
      transitionBuilder: _transition,
      child: child ?? _empty,
    );
  }
}
