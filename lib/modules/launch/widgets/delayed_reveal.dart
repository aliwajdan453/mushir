import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/foundations/app_motion.dart';

/// Shows nothing for [delay], then fades [child] in.
class DelayedReveal extends StatefulWidget {
  const DelayedReveal({super.key, required this.child, required this.delay});

  final Widget child;
  final Duration delay;

  @override
  State<DelayedReveal> createState() => _DelayedRevealState();
}

class _DelayedRevealState extends State<DelayedReveal>
    with SingleTickerProviderStateMixin {
  late final Timer _timer;
  late final AnimationController _fade = AnimationController(vsync: this);
  bool _shown = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer(widget.delay, _reveal);
  }

  @override
  void dispose() {
    _timer.cancel();
    _fade.dispose();
    super.dispose();
  }

  void _reveal() {
    if (!mounted) return;
    _fade.duration = AppMotion.of(context, AppMotion.medium);
    setState(() => _shown = true);
    _fade.forward();
  }

  @override
  Widget build(BuildContext context) {
    if (!_shown) return const SizedBox.shrink();
    return FadeTransition(opacity: _fade, child: widget.child);
  }
}
