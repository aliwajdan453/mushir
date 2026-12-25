import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/components/shimmer.dart';
import '../../../core/design_system/foundations/app_space.dart';
import 'masonry_delegate.dart';

/// Width of one grid cell for the given screen width, used for decode size.
double posterCellWidth(double screenWidth) =>
    (screenWidth - 2 * AppSpace.page - 2 * AppSpace.s12) / 3;

/// Decode width that covers the tallest masonry tile (cover fit scales by height).
double posterDecodeWidth(double screenWidth) =>
    posterCellWidth(screenWidth) * 1.75 / 1.5;

class PosterGridSkeleton extends StatelessWidget {
  const PosterGridSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.page),
      sliver: SliverGrid.builder(
        gridDelegate: const PosterMasonryDelegate(),
        itemCount: 9,
        itemBuilder: (_, _) => ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.poster),
          child: const Shimmer(),
        ),
      ),
    );
  }
}
