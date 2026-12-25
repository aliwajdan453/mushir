import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/components/pressable.dart';
import '../../../core/design_system/foundations/app_colors.dart';
import '../../../core/design_system/foundations/app_icons.dart';
import '../../../core/design_system/foundations/app_space.dart';
import '../../../core/design_system/foundations/app_springs.dart';
import '../../../shared/titles/models/title_format.dart';
import '../../../shared/titles/models/title_view.dart';
import '../../../shared/titles/widgets/poster_image.dart';

class PickTile extends StatefulWidget {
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
  State<PickTile> createState() => _PickTileState();
}

class _PickTileState extends State<PickTile>
    with SingleTickerProviderStateMixin {
  static const _selectedScale = 0.94;
  static const _radius = BorderRadius.all(Radius.circular(AppRadius.poster));

  // 0 when not picked, 1 when picked.
  late final AnimationController _progress = AnimationController.unbounded(
    value: widget.selected ? 1 : 0,
    vsync: this,
  );
  late final Animation<double> _scale = _progress.drive(
    Tween<double>(begin: 1, end: _selectedScale),
  );
  late bool _marked = widget.selected;

  @override
  void didUpdateWidget(PickTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selected != widget.selected) _moveTo(widget.selected);
  }

  @override
  void dispose() {
    _progress.dispose();
    super.dispose();
  }

  void _moveTo(bool selected) {
    final target = selected ? 1.0 : 0.0;
    if (selected) _marked = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _progress.value = target;
      _marked = selected;
      return;
    }
    _progress
        .animateWith(
          SpringSimulation(
            AppSprings.pressOf(context),
            _progress.value,
            target,
            _progress.velocity,
          ),
        )
        .whenComplete(_unmountMarks);
  }

  void _unmountMarks() {
    if (!mounted || widget.selected || !_marked) return;
    setState(() => _marked = false);
  }

  void _toggle() {
    HapticFeedback.lightImpact();
    widget.onToggle();
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.title;
    return Pressable(
      semanticLabel: titleSemantics(
        title.title,
        yearLabel(title.releaseDate, title.year),
        status: widget.selected ? 'selected' : null,
      ),
      selected: widget.selected,
      inkRadius: _radius,
      onTap: _toggle,
      child: ScaleTransition(
        scale: _scale,
        child: Stack(
          fit: StackFit.expand,
          children: [
            PosterImage(
              path: title.posterPath,
              title: title.title,
              cacheWidth: widget.cacheWidth,
            ),
            if (_marked) _Marks(opacity: _progress),
          ],
        ),
      ),
    );
  }
}

class _Marks extends StatelessWidget {
  const _Marks({required this.opacity});

  final Animation<double> opacity;

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: opacity,
    child: const IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: AppColors.pickSelectedDim,
          borderRadius: BorderRadius.all(Radius.circular(AppRadius.poster)),
        ),
        child: Center(child: _Check()),
      ),
    ),
  );
}

class _Check extends StatelessWidget {
  const _Check();

  @override
  Widget build(BuildContext context) => const DecoratedBox(
    decoration: BoxDecoration(color: AppColors.surface, shape: BoxShape.circle),
    child: SizedBox(
      width: AppSpace.s32,
      height: AppSpace.s32,
      child: AppIcon(AppIcons.check, size: 20, color: AppColors.ink),
    ),
  );
}
