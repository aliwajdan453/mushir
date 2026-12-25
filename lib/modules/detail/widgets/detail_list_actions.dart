import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/components/pressable.dart';
import '../../../core/design_system/foundations/app_colors.dart';
import '../../../core/design_system/foundations/app_motion.dart';
import '../../../core/design_system/foundations/app_space.dart';
import '../../../shared/titles/models/title_view.dart';
import '../../../shared/titles/view_models/marks.dart';
import 'detail_actions.dart';

/// Watchlist and favorite toggles for the top bar.
class DetailListActions extends ConsumerWidget {
  const DetailListActions({super.key, required this.title});

  final TitleView title;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final marks = ref.read(marksProvider.notifier);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _CircleToggle(
          key: const ValueKey('detail-watchlist'),
          label: 'Watchlist',
          on: title.watchlisted,
          icon: Icons.bookmark_border_rounded,
          onIcon: Icons.bookmark_rounded,
          enabled: !title.watched,
          onTap: () => runMark(
            context,
            () =>
                marks.setWatchlisted(title.id, title.type, !title.watchlisted),
          ),
        ),
        const SizedBox(width: AppSpace.s8),
        _CircleToggle(
          key: const ValueKey('detail-favorite'),
          label: 'Favorite',
          on: title.favorite,
          icon: Icons.favorite_border_rounded,
          onIcon: Icons.favorite_rounded,
          onTap: () => runMark(
            context,
            () => marks.setFavorite(title.id, title.type, !title.favorite),
          ),
        ),
      ],
    );
  }
}

class _CircleToggle extends StatelessWidget {
  const _CircleToggle({
    super.key,
    required this.label,
    required this.on,
    required this.icon,
    required this.onIcon,
    required this.onTap,
    this.enabled = true,
  });

  final String label;
  final bool on;
  final IconData icon;
  final IconData onIcon;
  final VoidCallback onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final shown = on ? onIcon : icon;
    return Pressable(
      semanticLabel: label,
      selected: on,
      haptic: true,
      onTap: enabled ? onTap : null,
      child: Container(
        width: AppSpace.minTarget,
        height: AppSpace.minTarget,
        decoration: const BoxDecoration(
          color: AppColors.backButtonFill,
          shape: BoxShape.circle,
        ),
        child: AnimatedSwitcher(
          duration: AppMotion.of(context, AppMotion.quick),
          transitionBuilder: (child, animation) =>
              ScaleTransition(scale: animation, child: child),
          child: Icon(
            shown,
            key: ValueKey(shown),
            size: 24,
            color: enabled ? AppColors.ink : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}
