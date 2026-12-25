import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/components/star_rating.dart';
import '../../../core/design_system/foundations/app_colors.dart';
import '../../../core/design_system/foundations/app_space.dart';
import '../../../core/design_system/foundations/app_text.dart';
import '../../../core/router/overlay_navigation.dart';

/// Returns the chosen rating, or null if dismissed. Tapping the current
/// value returns 0, which callers treat as "clear".
Future<int?> showRatingSheet(
  BuildContext context, {
  required String title,
  required int? current,
}) {
  return showModalBottomSheet<int>(
    context: context,
    backgroundColor: AppColors.surface,
    showDragHandle: true,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(AppRadius.sheet),
      ),
    ),
    builder: (_) => _RatingSheet(title: title, current: current),
  );
}

class _RatingSheet extends StatelessWidget {
  const _RatingSheet({required this.title, required this.current});

  final String title;
  final int? current;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.page,
          AppSpace.s8,
          AppSpace.page,
          AppSpace.s24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              title,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppText.heading,
            ),
            const SizedBox(height: AppSpace.s4),
            const Text('Rate this title', style: AppText.subhead),
            const SizedBox(height: AppSpace.s12),
            StarRating(
              rating: current,
              onChanged: (value) => context.dismissOverlay(value ?? 0),
            ),
          ],
        ),
      ),
    );
  }
}
