import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:movies_app/providers/catalog.dart';
import 'package:movies_app/ui/home/home_shell.dart';
import 'package:movies_app/ui/launch/delayed_reveal.dart';
import 'package:movies_app/ui/launch/error_screen.dart';
import 'package:movies_app/ui/launch/install_screen.dart';
import 'package:movies_app/ui/onboarding/onboarding_page.dart';
import 'package:movies_app/ui/theme.dart';

/// Decides what to show: install, onboarding or the app.
class AppGate extends ConsumerWidget {
  const AppGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final install = ref.watch(catalogInstallProvider);
    final onboarding = ref.watch(onboardingProvider);
    final installed = install.value?.ready ?? false;

    final Widget screen;
    if (install.hasError && !installed) {
      screen = ErrorScreen(
        key: const ValueKey('install-error'),
        title: 'Could not set up your library',
        message: 'Check that there is free space on this phone, then retry.',
        onRetry: () => ref.invalidate(catalogInstallProvider),
      );
    } else if (!installed) {
      final progress = install.value?.progress;
      screen = progress == null
          ? const DelayedReveal(
              key: ValueKey('install-wait'),
              delay: Duration(milliseconds: 400),
              child: InstallScreen(progress: null),
            )
          : InstallScreen(key: const ValueKey('install'), progress: progress);
    } else if (onboarding.value == null) {
      screen = onboarding.hasError
          ? ErrorScreen(
              key: const ValueKey('onboarding-error'),
              title: 'Something went wrong',
              message: 'Your library could not be opened.',
              onRetry: () => ref.invalidate(onboardingProvider),
            )
          : const ColoredBox(
              key: ValueKey('blank'),
              color: AppColors.canvas,
              child: SizedBox.expand(),
            );
    } else if (onboarding.value!) {
      screen = const HomeShell(key: ValueKey('home'));
    } else {
      screen = const OnboardingPage(key: ValueKey('onboarding'));
    }

    return AnimatedSwitcher(
      duration: AppMotion.of(context, AppMotion.medium),
      switchInCurve: AppMotion.curve,
      child: screen,
    );
  }
}
