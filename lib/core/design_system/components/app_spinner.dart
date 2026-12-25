import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../foundations/app_colors.dart';
import '../foundations/platform_widget.dart';

class AppSpinner extends PlatformWidget {
  const AppSpinner({super.key, this.size = 24});

  final double size;

  @override
  Widget buildCupertino(BuildContext context) =>
      CupertinoActivityIndicator(radius: size / 2, color: AppColors.ink);

  @override
  Widget buildMaterial(BuildContext context) => SizedBox.square(
    dimension: size,
    child: const LoadingIndicator(color: AppColors.ink),
  );
}
