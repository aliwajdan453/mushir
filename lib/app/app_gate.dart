import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/catalog/catalog_install_provider.dart';
import '../core/design_system/foundations/app_motion.dart';
import '../modules/launch/widgets/delayed_reveal.dart';
import '../modules/launch/widgets/error_screen.dart';
import '../modules/launch/widgets/install_screen.dart';
import '../modules/launch/widgets/launch_mark.dart';
import '../modules/onboarding/views/onboarding_page.dart';
import '../shared/onboarding/view_models/onboarding.dart';
import 'home_shell.dart';

class AppGate extends ConsumerWidget {
  const AppGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AnimatedSwitcher(
      duration: AppMotion.of(context, AppMotion.medium),
      switchInCurve: AppMotion.curve,
      child: _screen(ref),
    );
  }

  Widget _screen(WidgetRef ref) {
    final install = ref.watch(catalogInstallProvider);
    final onboarding = ref.watch(onboardingProvider);
    final installed = install.value?.ready ?? false;

    if (install.hasError && !installed) {
      return ErrorScreen(
        key: const ValueKey('install-error'),
        title: 'Could not set up your library',
        message: 'Check that there is free space on this phone, then retry.',
        onRetry: () => ref.invalidate(catalogInstallProvider),
      );
    } else if (!installed) {
      final progress = install.value?.progress;
      return progress == null
          ? const DelayedReveal(
              key: ValueKey('install-wait'),
              delay: AppMotion.installReveal,
              child: InstallScreen(progress: null),
            )
          : InstallScreen(key: const ValueKey('install'), progress: progress);
    } else if (onboarding.value == null) {
      return onboarding.hasError
          ? ErrorScreen(
              key: const ValueKey('onboarding-error'),
              title: 'Something went wrong',
              message: 'Your library could not be opened.',
              onRetry: () => ref.invalidate(onboardingProvider),
            )
          // Same key as the install wait, so the mark does not cross-fade.
          : const DelayedReveal(
              key: ValueKey('install-wait'),
              delay: AppMotion.installReveal,
              child: LaunchMark(),
            );
    } else if (onboarding.value!) {
      return const HomeShell(key: ValueKey('home'));
    } else {
      return const OnboardingPage(key: ValueKey('onboarding'));
    }
  }
}
