import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/foundations/app_colors.dart';
import '../../../core/design_system/foundations/app_space.dart';
import '../../../core/design_system/foundations/app_text.dart';
import '../../../shared/titles/models/title_view.dart';

/// Director/creator, cast and a few facts. Missing parts are left out.
class DetailCredits extends StatelessWidget {
  const DetailCredits({super.key, required this.title});

  final TitleView title;

  @override
  Widget build(BuildContext context) {
    final t = title;
    final facts = <(String, String)>[
      if (t.status != null && t.status!.isNotEmpty) ('Status', t.status!),
      if (t.originalLanguage.isNotEmpty)
        ('Language', t.originalLanguage.toUpperCase()),
      if (t.countries.isNotEmpty) ('Country', t.countries.join(', ')),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (t.directors.isNotEmpty)
          _Block(
            heading: t.type == 'tv' ? 'Created by' : 'Directed by',
            text: t.directors.join(', '),
          ),
        if (t.cast.isNotEmpty)
          _Block(heading: 'Cast', text: t.cast.take(14).join(', ')),
        if (facts.isNotEmpty) ...[
          const SizedBox(height: AppSpace.s24),
          DecoratedBox(
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadius.card),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpace.s16,
                vertical: AppSpace.s8,
              ),
              child: Column(
                children: [
                  for (final (label, value) in facts)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: AppSpace.s8,
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(label, style: AppText.subhead),
                          const SizedBox(width: AppSpace.s16),
                          Expanded(
                            child: Text(
                              value,
                              textAlign: TextAlign.end,
                              style: AppText.callout,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _Block extends StatelessWidget {
  const _Block({required this.heading, required this.text});

  final String heading;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: AppSpace.s24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(header: true, child: Text(heading, style: AppText.heading)),
          const SizedBox(height: AppSpace.s8),
          Text(
            text,
            style: AppText.body.copyWith(color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }
}
