import 'package:material_ui/material_ui.dart';

extension PlatformContext on BuildContext {
  bool get isCupertino => Theme.of(this).platform == TargetPlatform.iOS;
}

/// One widget, two native layouts; the theme platform decides.
abstract class PlatformWidget extends StatelessWidget {
  const PlatformWidget({super.key});

  Widget buildCupertino(BuildContext context);

  Widget buildMaterial(BuildContext context);

  @override
  Widget build(BuildContext context) =>
      context.isCupertino ? buildCupertino(context) : buildMaterial(context);
}
