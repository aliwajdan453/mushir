import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/components/app_circle_button.dart';
import '../../../core/design_system/foundations/app_icons.dart';
import '../../../shared/titles/models/title_view.dart';
import '../../../shared/titles/view_models/marks.dart';
import '../../../shared/titles/widgets/mark_actions.dart';

/// Watchlist toggle for the top bar; off once the title is watched.
class DetailWatchlistButton extends ConsumerWidget {
  const DetailWatchlistButton({super.key, required this.title});

  final TitleView title;

  void _toggle(BuildContext context, WidgetRef ref) => runMark(
    context,
    () => ref
        .read(marksProvider.notifier)
        .setWatchlisted(title.id, title.type, !title.watchlisted),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) => AppCircleButton(
    key: const ValueKey('detail-watchlist'),
    semanticLabel: 'Watchlist',
    selected: title.watchlisted,
    icon: AppIcons.watchlist,
    selectedIcon: AppIcons.watchlistFilled,
    onPressed: title.watched ? null : () => _toggle(context, ref),
  );
}

/// Favorite toggle for the top bar.
class DetailFavoriteButton extends ConsumerWidget {
  const DetailFavoriteButton({super.key, required this.title});

  final TitleView title;

  void _toggle(BuildContext context, WidgetRef ref) => runMark(
    context,
    () => ref
        .read(marksProvider.notifier)
        .setFavorite(title.id, title.type, !title.favorite),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) => AppCircleButton(
    key: const ValueKey('detail-favorite'),
    semanticLabel: 'Favorite',
    selected: title.favorite,
    icon: AppIcons.favorite,
    selectedIcon: AppIcons.favoriteFilled,
    onPressed: () => _toggle(context, ref),
  );
}
