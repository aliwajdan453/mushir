import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/components/pressable.dart';
import '../../../core/design_system/foundations/app_colors.dart';
import '../../../core/design_system/foundations/app_motion.dart';
import '../../../core/design_system/foundations/app_space.dart';
import '../../../shared/titles/models/title_format.dart';
import '../../../shared/titles/models/title_view.dart';
import '../../../shared/titles/widgets/poster_image.dart';

class PickTile extends StatelessWidget {
  const PickTile({
    super.key,
    required this.title,
    required this.selected,
    required this.cacheWidth,
    required this.onToggle,
  });

  final TitleView title;
  final bool selected;
  final double cacheWidth;
  final VoidCallback onToggle;

  void _toggle() {
    HapticFeedback.lightImpact();
    onToggle();
  }

  @override
  Widget build(BuildContext context) {
    return Pressable(
      semanticLabel: titleSemantics(
        title.title,
        yearLabel(title.releaseDate, title.year),
        status: selected ? 'selected' : null,
      ),
      selected: selected,
      onTap: _toggle,
      child: AnimatedScale(
        scale: selected ? 0.94 : 1,
        duration: AppMotion.of(context, AppMotion.quick),
        curve: AppMotion.curve,
        child: Stack(
          fit: StackFit.expand,
          children: [
            PosterImage(
              path: title.posterPath,
              title: title.title,
              cacheWidth: cacheWidth,
            ),
            IgnorePointer(
              child: AnimatedContainer(
                duration: AppMotion.of(context, AppMotion.quick),
                decoration: BoxDecoration(
                  color: selected
                      ? AppColors.pickSelectedDim
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(AppRadius.poster),
                ),
              ),
            ),
            Center(
              child: AnimatedOpacity(
                opacity: selected ? 1 : 0,
                duration: AppMotion.of(context, AppMotion.quick),
                child: Container(
                  width: AppSpace.s32,
                  height: AppSpace.s32,
                  decoration: const BoxDecoration(
                    color: AppColors.surface,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.check_rounded,
                    size: 20,
                    color: AppColors.ink,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
