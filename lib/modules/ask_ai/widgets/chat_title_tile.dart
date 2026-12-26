import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/components/pressable.dart';
import '../../../core/design_system/foundations/app_colors.dart';
import '../../../core/design_system/foundations/app_icons.dart';
import '../../../core/design_system/foundations/app_space.dart';
import '../../../core/design_system/foundations/app_text.dart';
import '../../../core/router/app_navigator.dart';
import '../../../shared/titles/models/title_format.dart';
import '../../../shared/titles/models/title_view.dart';
import '../../../shared/titles/navigation/open_title.dart';
import '../../../shared/titles/widgets/poster_hero.dart';
import '../../../shared/titles/widgets/poster_image.dart';
import '../../../shared/titles/widgets/watched_badge.dart';

const _reasonLines = 3;
const _posterWidth = AppSpace.s64;
const _posterHeight = AppSpace.s64 * 1.5;

/// A catalog title in the chat, with the model's [reason] when it gave one.
class ChatTitleTile extends ConsumerWidget {
  const ChatTitleTile({
    super.key,
    required this.title,
    required this.heroTag,
    this.reason = '',
  });

  final TitleView title;
  final Object heroTag;
  final String reason;

  String get _semanticLabel {
    final year = yearLabel(title.releaseDate, title.year);
    final score = _score;
    return [
      title.title,
      ?year,
      if (score != null) 'score $score',
      if (title.watched) 'watched',
      if (reason.isNotEmpty) reason,
    ].join(', ');
  }

  String? get _score {
    final vote = title.voteAverage;
    return vote != null && vote > 0 ? vote.toStringAsFixed(1) : null;
  }

  void _open(WidgetRef ref) {
    ref
        .read(appNavigatorProvider)
        .openTitle(
          id: title.id,
          type: title.type,
          seed: title,
          heroTag: heroTag,
        );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final year = yearLabel(title.releaseDate, title.year);
    final score = _score;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.s4),
      child: Pressable(
        semanticLabel: _semanticLabel,
        onTap: () => _open(ref),
        inkRadius: const BorderRadius.all(Radius.circular(AppRadius.card)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppSpace.minTarget),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadius.card),
            ),
            child: Padding(
              padding: const EdgeInsets.all(AppSpace.s12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: _posterWidth,
                    height: _posterHeight,
                    child: PosterHero(
                      tag: heroTag,
                      radius: AppRadius.poster,
                      child: PosterImage(
                        path: title.posterPath,
                        title: title.title,
                        cacheWidth: _posterWidth,
                        radius: 0,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpace.s12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.headline,
                        ),
                        const SizedBox(height: AppSpace.s4),
                        Wrap(
                          spacing: AppSpace.s8,
                          runSpacing: AppSpace.s4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            if (year != null)
                              Text(year, style: AppText.footnote),
                            if (score != null) _Score(score),
                            if (title.watched) const _Watched(),
                          ],
                        ),
                        if (reason.isNotEmpty) ...[
                          const SizedBox(height: AppSpace.s8),
                          Text(
                            reason,
                            maxLines: _reasonLines,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.subhead,
                          ),
                        ],
                      ],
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

class _Score extends StatelessWidget {
  const _Score(this.score);

  final String score;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const AppIcon(AppIcons.star, size: 12, color: AppColors.ink),
        const SizedBox(width: AppSpace.s4),
        Text(score, style: AppText.footnote),
      ],
    );
  }
}

class _Watched extends StatelessWidget {
  const _Watched();

  @override
  Widget build(BuildContext context) {
    return const Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        WatchedBadge(size: 16),
        SizedBox(width: AppSpace.s4),
        Text('Watched', style: AppText.footnote),
      ],
    );
  }
}
