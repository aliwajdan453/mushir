import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/foundations/app_colors.dart';
import '../../../core/design_system/foundations/app_motion.dart';
import '../../../core/design_system/foundations/app_space.dart';
import '../../../core/design_system/foundations/app_text.dart';
import 'delayed_reveal.dart';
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
    final percent = progress == null ? null : (progress! * 100).round();
    final media = MediaQuery.of(context);
    return Scaffold(
      body: Stack(
        children: [
          const Positioned.fill(child: LaunchMark()),
          if (showProgress)
            Positioned(
              top: media.size.height / 2 + LaunchMark.size / 2 + AppSpace.s32,
              left: AppSpace.s32 + media.padding.left,
              right: AppSpace.s32 + media.padding.right,
              bottom: media.padding.bottom,
              child: DelayedReveal(
                delay: AppMotion.installReveal,
                child: SingleChildScrollView(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 280),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Setting up your library',
                            textAlign: TextAlign.center,
                            style: AppText.body.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: AppSpace.s16),
                          Semantics(
                            label: 'Setting up your library',
                            value: percent == null ? null : '$percent percent',
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(
                                AppRadius.pill,
                              ),
                              child: LinearProgressIndicator(
                                key: const ValueKey('install-progress'),
                                value: progress?.clamp(0.0, 1.0),
                                minHeight: AppSpace.s4,
                                color: AppColors.ink,
                                backgroundColor: AppColors.fill,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
