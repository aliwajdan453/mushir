import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/components/primary_button.dart';
import '../../../core/design_system/foundations/app_colors.dart';
import '../../../core/design_system/foundations/app_space.dart';
import '../../../core/design_system/foundations/app_text.dart';

/// Full-screen failure with a Retry. Never shows raw exception text.
class ErrorScreen extends StatelessWidget {
  const ErrorScreen({
    super.key,
    required this.title,
    required this.message,
    required this.onRetry,
  });

  final String title;
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpace.s32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 320),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: AppText.title,
                  ),
                  const SizedBox(height: AppSpace.s8),
                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: AppText.body.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: AppSpace.s24),
                  PrimaryButton(
                    key: const ValueKey('retry'),
                    label: 'Retry',
                    onPressed: onRetry,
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
