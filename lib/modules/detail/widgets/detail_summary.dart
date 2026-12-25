import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/foundations/app_colors.dart';
import '../../../core/design_system/foundations/app_motion.dart';
import '../../../core/design_system/foundations/app_space.dart';
import '../../../core/design_system/foundations/app_text.dart';
import '../../../shared/titles/models/genre_labels.dart';
import '../../../shared/titles/models/title_view.dart';

/// Rating, genres, tagline and expandable overview.
class DetailSummary extends StatefulWidget {
  const DetailSummary({super.key, required this.title});

  final TitleView title;

  @override
  State<DetailSummary> createState() => _DetailSummaryState();
}

class _DetailSummaryState extends State<DetailSummary> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final t = widget.title;
    final overview = t.overview.trim();
    final long = overview.length > 220;
    final tagline = t.tagline?.trim();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (t.genreIds.isNotEmpty) ...[
          Wrap(
            spacing: AppSpace.s8,
            runSpacing: AppSpace.s8,
            children: [
              for (final id in t.genreIds)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpace.s12,
                    vertical: AppSpace.s4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.fill,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                  child: Text(
                    genreLabel(id),
                    style: AppText.caption.copyWith(color: AppColors.ink),
                  ),
                ),
            ],
          ),
        ],
        if (tagline != null && tagline.isNotEmpty) ...[
          const SizedBox(height: AppSpace.s16),
          Text(
            tagline,
            style: AppText.body.copyWith(
              fontStyle: FontStyle.italic,
              color: AppColors.textSecondary,
            ),
          ),
        ],
        if (overview.isNotEmpty) ...[
          const SizedBox(height: AppSpace.s16),
          AnimatedSize(
            duration: AppMotion.of(context, AppMotion.quick),
            curve: AppMotion.curve,
            alignment: Alignment.topCenter,
            child: Text(
              overview,
              key: const ValueKey('overview'),
              maxLines: _expanded || !long ? null : 4,
              overflow: TextOverflow.fade,
              style: AppText.body,
            ),
          ),
          if (long)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                key: const ValueKey('overview-toggle'),
                onPressed: () => setState(() => _expanded = !_expanded),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.ink,
                  minimumSize: const Size(0, AppSpace.minTarget),
                  padding: EdgeInsets.zero,
                  alignment: Alignment.centerLeft,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  textStyle: AppText.label,
                ),
                child: Text(_expanded ? 'Less' : 'More'),
              ),
            ),
        ],
      ],
    );
  }
}
