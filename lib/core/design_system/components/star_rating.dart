import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../foundations/app_colors.dart';
import '../foundations/app_icons.dart';
import '../foundations/app_space.dart';
import 'spring_press.dart';

/// 44 pt targets; tapping the current value clears it.
class StarRating extends StatelessWidget {
  const StarRating({
    super.key,
    required this.rating,
    required this.onChanged,
    this.size = 32,
  });

  final int? rating;
  final ValueChanged<int?> onChanged;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var star = 1; star <= 5; star++)
          _Star(
            key: ValueKey('star-$star'),
            star: star,
            filled: rating != null && star <= rating!,
            selected: rating == star,
            size: size,
            onTap: () => _tap(star),
          ),
      ],
    );
  }

  void _tap(int star) {
    HapticFeedback.selectionClick();
    onChanged(rating == star ? null : star);
  }
}

class _Star extends StatefulWidget {
  const _Star({
    super.key,
    required this.star,
    required this.filled,
    required this.selected,
    required this.size,
    required this.onTap,
  });

  final int star;
  final bool filled;
  final bool selected;
  final double size;
  final VoidCallback onTap;

  @override
  State<_Star> createState() => _StarState();
}

class _StarState extends State<_Star>
    with SingleTickerProviderStateMixin, SpringScaleState<_Star> {
  @override
  double get pressedScale => 1.3;

  void _tap() {
    if (!MediaQuery.disableAnimationsOf(context)) {
      scale.value = pressedScale;
      pressUp();
    }
    widget.onTap();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: widget.selected,
      label: '${widget.star} ${widget.star == 1 ? 'star' : 'stars'}',
      excludeSemantics: true,
      onTap: _tap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _tap,
        child: SizedBox(
          width: AppSpace.s48,
          height: AppSpace.s48,
          child: ScaleTransition(
            scale: scale,
            child: AppIcon(
              widget.filled ? AppIcons.star : AppIcons.starOutline,
              size: widget.size,
              color: AppColors.ink,
            ),
          ),
        ),
      ),
    );
  }
}
