import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/foundations/app_space.dart';
import '../../../core/design_system/foundations/app_text.dart';

/// A horizontal row of filter pills that grows with the text scale.
class ChipRow extends StatelessWidget {
  const ChipRow({super.key, required this.children});

  final List<Widget> children;

  double _height(TextScaler scaler) {
    final line = scaler.scale(
      AppText.callout.fontSize! * AppText.callout.height!,
    );
    return line + AppSpace.s32;
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: _height(MediaQuery.textScalerOf(context)),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.page),
        itemCount: children.length,
        separatorBuilder: (_, _) => const SizedBox(width: AppSpace.s8),
        itemBuilder: (_, i) => children[i],
      ),
    );
  }
}
