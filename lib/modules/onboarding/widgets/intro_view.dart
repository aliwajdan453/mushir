import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/components/primary_button.dart';
import '../../../core/design_system/foundations/app_colors.dart';
import '../../../core/design_system/foundations/app_icons.dart';
import '../../../core/design_system/foundations/app_space.dart';
import '../../../core/design_system/foundations/app_text.dart';
import '../../../shared/backup/widgets/import_backup_button.dart';

class IntroView extends StatelessWidget {
  const IntroView({super.key, required this.onStart});

  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.page),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: AppSpace.s48),
                    const Text('Welcome to Mushir', style: AppText.largeTitle),
                    const SizedBox(height: AppSpace.s8),
                    Text(
                      'Find your next movie or show from the ones you already like.',
                      style: AppText.body.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: AppSpace.s32),
                    const _Row(
                      icon: AppIcons.discoverFilled,
                      title: 'Swipe to discover',
                      body: 'Go through suggestions based on your taste.',
                    ),
                    const _Row(
                      icon: AppIcons.watchlist,
                      title: 'Keep your lists',
                      body: 'Save what to watch next and mark your favorites.',
                    ),
                    const _Row(
                      icon: AppIcons.private,
                      title: 'Stays on your phone',
                      body: 'No account. Your picks and ratings never leave this device.',
                    ),
                    const SizedBox(height: AppSpace.s16),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.page,
                AppSpace.s12,
                AppSpace.page,
                AppSpace.s12,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: double.infinity,
                    child: PrimaryButton(
                      key: const ValueKey('onboarding-start'),
                      label: 'Get started',
                      onPressed: onStart,
                    ),
                  ),
                  const ImportBackupButton(key: ValueKey('onboarding-import')),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.icon, required this.title, required this.body});

  final AppIconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.s20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ExcludeSemantics(
            child: AppIcon(icon, size: 24, color: AppColors.ink),
          ),
          const SizedBox(width: AppSpace.s16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppText.label),
                const SizedBox(height: AppSpace.s4),
                Text(
                  body,
                  style: AppText.footnote.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
