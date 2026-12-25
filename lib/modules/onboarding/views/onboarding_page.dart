import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/foundations/app_colors.dart';
import '../../../core/design_system/foundations/app_motion.dart';
import '../widgets/intro_view.dart';
import 'picker_page.dart';

class OnboardingPage extends StatefulWidget {
  const OnboardingPage({super.key});

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  bool _started = false;

  void _start() {
    unawaited(HapticFeedback.lightImpact());
    setState(() => _started = true);
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppColors.canvas,
      child: AnimatedSwitcher(
        duration: AppMotion.of(context, AppMotion.medium),
        switchInCurve: const Interval(0.5, 1, curve: AppMotion.curve),
        switchOutCurve: const Interval(0.5, 1),
        child: _started
            ? const PickerPage(key: ValueKey('picker'))
            : IntroView(key: const ValueKey('intro'), onStart: _start),
      ),
    );
  }
}
