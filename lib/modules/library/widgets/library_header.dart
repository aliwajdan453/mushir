import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/foundations/app_text.dart';

enum LibraryMenuAction { redoOnboarding }

class LibraryHeader extends StatelessWidget {
  const LibraryHeader({super.key, required this.onMenu});

  final ValueChanged<LibraryMenuAction> onMenu;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Expanded(child: Text('Library', style: AppText.largeTitle)),
        PopupMenuButton<LibraryMenuAction>(
          key: const ValueKey('library-menu'),
          tooltip: 'More',
          icon: const Icon(Icons.more_horiz_rounded),
          iconSize: 24,
          constraints: const BoxConstraints(minWidth: 200),
          onSelected: onMenu,
          itemBuilder: (_) => const [
            PopupMenuItem(
              value: LibraryMenuAction.redoOnboarding,
              child: Text('Redo onboarding'),
            ),
          ],
        ),
      ],
    );
  }
}
