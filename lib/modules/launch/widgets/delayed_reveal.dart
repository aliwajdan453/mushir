import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/foundations/app_colors.dart';

/// Shows an empty canvas first and the child after [delay], so a fast
/// start never flashes the child.
class DelayedReveal extends StatefulWidget {
  const DelayedReveal({super.key, required this.child, required this.delay});

  final Widget child;
  final Duration delay;

  @override
  State<DelayedReveal> createState() => _DelayedRevealState();
}

class _DelayedRevealState extends State<DelayedReveal> {
  late final Timer _timer;
  bool _shown = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer(widget.delay, () {
      if (mounted) setState(() => _shown = true);
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _shown
        ? widget.child
        : const ColoredBox(color: AppColors.canvas, child: SizedBox.expand());
  }
}
