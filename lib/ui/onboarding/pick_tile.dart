import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:movies_app/data/title_view.dart';
import 'package:movies_app/ui/common/poster_image.dart';
import 'package:movies_app/ui/common/pressable.dart';
import 'package:movies_app/ui/format.dart';
import 'package:movies_app/ui/theme.dart';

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

  @override
  Widget build(BuildContext context) {
    return Pressable(
      semanticLabel: titleSemantics(
        title.title,
        yearLabel(title.releaseDate, title.year),
        status: selected ? 'selected' : null,
      ),
      selected: selected,
      pressedScale: 0.97,
      onTap: () {
        HapticFeedback.lightImpact();
        onToggle();
      },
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
                      ? const Color(0x73000000)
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
