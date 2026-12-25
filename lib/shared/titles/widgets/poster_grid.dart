import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/foundations/app_colors.dart';
import '../../../core/design_system/foundations/app_space.dart';

const posterGridDelegate = SliverGridDelegateWithFixedCrossAxisCount(
  crossAxisCount: 3,
  mainAxisSpacing: AppSpace.s12,
  crossAxisSpacing: AppSpace.s12,
  childAspectRatio: 2 / 3,
);

/// Width of one grid cell for the given screen width, used for decode size.
double posterCellWidth(double screenWidth) =>
    (screenWidth - 2 * AppSpace.page - 2 * AppSpace.s12) / 3;

class PosterGridSkeleton extends StatelessWidget {
  const PosterGridSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.page),
      sliver: SliverGrid.builder(
        gridDelegate: posterGridDelegate,
        itemCount: 9,
        itemBuilder: (_, _) => DecoratedBox(
          decoration: BoxDecoration(
            color: AppColors.fill,
            borderRadius: BorderRadius.circular(AppRadius.poster),
          ),
        ),
      ),
    );
  }
}
