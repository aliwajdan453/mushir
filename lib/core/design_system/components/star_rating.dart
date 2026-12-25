import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../foundations/app_colors.dart';
import '../foundations/app_space.dart';

/// Five stars with 44 pt targets. Tapping the current value clears it.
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
          Semantics(
            button: true,
            selected: rating == star,
            label: '$star ${star == 1 ? 'star' : 'stars'}',
            excludeSemantics: true,
            onTap: () => _tap(star),
            child: GestureDetector(
              key: ValueKey('star-$star'),
              behavior: HitTestBehavior.opaque,
              onTap: () => _tap(star),
              child: SizedBox(
                width: AppSpace.s48,
                height: AppSpace.s48,
                child: Icon(
                  rating != null && star <= rating!
                      ? Icons.star_rounded
                      : Icons.star_outline_rounded,
                  size: size,
                  color: AppColors.ink,
                ),
              ),
            ),
          ),
      ],
    );
  }

  void _tap(int star) {
    HapticFeedback.selectionClick();
    onChanged(rating == star ? null : star);
  }
}
