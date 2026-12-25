import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/components/pressable.dart';
import '../../../core/design_system/foundations/app_colors.dart';
import '../../../core/design_system/foundations/app_icons.dart';
import '../../../core/design_system/foundations/app_space.dart';
import '../../../core/design_system/foundations/app_text.dart';
import '../../../shared/titles/widgets/rating_sheet.dart';

/// The user's review, or the prompt for one; tapping opens the rating sheet.
class ReviewCard extends StatelessWidget {
  const ReviewCard({
    super.key,
    required this.rating,
    required this.review,
    required this.onTap,
  });

  final int? rating;
  final String? review;
  final VoidCallback onTap;

  static const _radius = BorderRadius.all(Radius.circular(AppRadius.control));

  @override
  Widget build(BuildContext context) {
    final text = review;
    final shown = text ?? '${reviewPrompt(rating)} (optional)';
    return Pressable(
      key: const ValueKey('detail-review'),
      semanticLabel: shown,
      onTap: onTap,
      inkRadius: _radius,
      child: Container(
        constraints: const BoxConstraints(minHeight: AppSpace.minTarget),
        padding: const EdgeInsets.all(AppSpace.s12),
        decoration: const BoxDecoration(
          color: AppColors.fill,
          borderRadius: _radius,
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                shown,
                style: text == null
                    ? AppText.body.copyWith(color: AppColors.textSecondary)
                    : AppText.body,
              ),
            ),
            const SizedBox(width: AppSpace.s8),
            const AppIcon(
              AppIcons.edit,
              size: 20,
              color: AppColors.textSecondary,
            ),
          ],
        ),
      ),
    );
  }
}
