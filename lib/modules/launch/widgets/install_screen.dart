import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/components/delayed_reveal.dart';
import '../../../core/design_system/foundations/app_colors.dart';
import '../../../core/design_system/foundations/app_motion.dart';
import '../../../core/design_system/foundations/app_space.dart';
import '../../../core/design_system/foundations/app_text.dart';
import 'launch_mark.dart';

class InstallScreen extends StatelessWidget {
  const InstallScreen({
    super.key,
    required this.progress,
    required this.showProgress,
  });

  /// 0..1, or null when progress is not known yet.
  final double? progress;

  /// Whether the text and bar may show, after the reveal delay.
  final bool showProgress;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final padding = MediaQuery.paddingOf(context);
    return Scaffold(
      body: Stack(
        children: [
          const Positioned.fill(child: LaunchMark()),
          if (showProgress)
            Positioned(
              top: size.height / 2 + LaunchMark.size / 2 + AppSpace.s32,
              left: AppSpace.s32 + padding.left,
              right: AppSpace.s32 + padding.right,
              bottom: padding.bottom,
              child: DelayedReveal(
                delay: AppMotion.installReveal,
                child: _Progress(progress: progress),
              ),
            ),
        ],
      ),
    );
  }
}

class _Progress extends StatelessWidget {
  const _Progress({required this.progress});

  final double? progress;

  String? get _value =>
      progress == null ? null : '${(progress! * 100).round()} percent';

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 280),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Setting up your library',
              textAlign: TextAlign.center,
              style: AppText.body.copyWith(color: AppColors.textSecondary),
            ),
            const SizedBox(height: AppSpace.s16),
            Semantics(
              label: 'Setting up your library',
              value: _value,
              child: _Bar(progress: progress),
            ),
          ],
        ),
      ),
    ),
  );
}

class _Bar extends StatelessWidget {
  const _Bar({required this.progress});

  final double? progress;

  @override
  Widget build(BuildContext context) {
    final value = progress?.clamp(0.0, 1.0);
    if (value == null) return const _Indicator(value: null);
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: value),
      duration: AppMotion.of(context, AppMotion.medium),
      curve: AppMotion.curve,
      builder: (context, shown, _) => _Indicator(value: shown),
    );
  }
}

class _Indicator extends StatelessWidget {
  const _Indicator({required this.value});

  final double? value;

  @override
  Widget build(BuildContext context) => LinearProgressIndicator(
    key: const ValueKey('install-progress'),
    value: value,
    minHeight: AppSpace.s4,
    borderRadius: const BorderRadius.all(Radius.circular(AppRadius.pill)),
    color: AppColors.ink,
    backgroundColor: AppColors.fill,
  );
}
