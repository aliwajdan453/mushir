import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../foundations/app_colors.dart';
import '../foundations/app_icons.dart';
import '../foundations/app_space.dart';
import '../foundations/app_text.dart';
import '../foundations/platform_widget.dart';
import 'pressable.dart';

class AppMenuItem<T> {
  const AppMenuItem({
    required this.value,
    required this.label,
    this.destructive = false,
  });

  final T value;
  final String label;
  final bool destructive;
}

class AppMenuButton<T> extends PlatformWidget {
  const AppMenuButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.items,
    required this.onSelected,
  });

  final AppIconData icon;
  final String tooltip;
  final List<AppMenuItem<T>> items;
  final ValueChanged<T> onSelected;

  @override
  Widget buildCupertino(BuildContext context) {
    return CupertinoMenuAnchor(
      menuChildren: [
        for (final item in items)
          CupertinoMenuItem(
            isDestructiveAction: item.destructive,
            onPressed: () => onSelected(item.value),
            child: Text(
              item.label,
              style: item.destructive
                  ? AppText.body.copyWith(color: AppColors.danger)
                  : AppText.body,
            ),
          ),
      ],
      builder: (context, controller, _) => Pressable(
        semanticLabel: tooltip,
        onTap: controller.isOpen ? controller.close : controller.open,
        child: _MenuGlyph(icon),
      ),
    );
  }

  @override
  Widget buildMaterial(BuildContext context) {
    return PopupMenuButton<T>(
      tooltip: tooltip,
      padding: EdgeInsets.zero,
      splashRadius: AppSpace.minTarget / 2,
      onSelected: onSelected,
      itemBuilder: (_) => [
        for (final item in items)
          PopupMenuItem<T>(
            value: item.value,
            child: Text(
              item.label,
              style: item.destructive
                  ? const TextStyle(color: AppColors.danger)
                  : null,
            ),
          ),
      ],
      child: _MenuGlyph(icon),
    );
  }
}

class _MenuGlyph extends StatelessWidget {
  const _MenuGlyph(this.icon);

  final AppIconData icon;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: AppSpace.minTarget,
    // The dots fill the middle of the glyph; this puts them on the edge.
    child: Align(
      alignment: Alignment.centerRight,
      child: Transform.translate(
        offset: const Offset(AppSpace.s8, 0),
        child: AppIcon(icon, size: AppSpace.s20, color: AppColors.ink),
      ),
    ),
  );
}
