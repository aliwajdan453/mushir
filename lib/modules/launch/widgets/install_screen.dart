import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/foundations/app_colors.dart';
import '../../../core/design_system/foundations/app_space.dart';
import '../../../core/design_system/foundations/app_text.dart';

/// First-run screen: app name, one line, determinate progress.
class InstallScreen extends StatelessWidget {
  const InstallScreen({super.key, required this.progress});

  /// 0..1, or null when progress is not known yet.
  final double? progress;

  @override
  Widget build(BuildContext context) {
    final percent = progress == null ? null : (progress! * 100).round();
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpace.s32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 280),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Movies',
                    textAlign: TextAlign.center,
                    style: AppText.largeTitle,
                  ),
                  const SizedBox(height: AppSpace.s8),
                  Text(
                    'Setting up your library',
                    textAlign: TextAlign.center,
                    style: AppText.body.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: AppSpace.s32),
                  Semantics(
                    label: 'Setting up your library',
                    value: percent == null ? null : '$percent percent',
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadius.pill),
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
    );
  }
}
