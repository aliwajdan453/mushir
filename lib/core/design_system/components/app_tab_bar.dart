import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../foundations/app_colors.dart';
import '../foundations/app_icons.dart';
import '../foundations/app_space.dart';
import '../foundations/platform_widget.dart';

class AppTab {
  const AppTab({
    required this.label,
    required this.icon,
    required this.activeIcon,
  });

  final String label;
  final AppIconData icon;
  final AppIconData activeIcon;
}

/// Bottom tabs. Taps on the active tab are reported too.
class AppTabBar extends PlatformWidget {
  const AppTabBar({
    super.key,
    required this.tabs,
    required this.index,
    required this.onTap,
  });

  final List<AppTab> tabs;
  final int index;
  final ValueChanged<int> onTap;

  void _select(int next) {
    if (next != index) HapticFeedback.selectionClick();
    onTap(next);
  }

  @override
  Widget buildCupertino(BuildContext context) => CupertinoTabBar(
    currentIndex: index,
    onTap: _select,
    backgroundColor: MediaQuery.highContrastOf(context)
        ? AppColors.canvas
        : AppColors.barBackground,
    activeColor: AppColors.ink,
    inactiveColor: AppColors.textSecondary,
    iconSize: 26,
    // Items sit at the bottom, so extra height becomes top padding.
    height: AppSpace.s48 + AppSpace.s8,
    border: const Border(
      top: BorderSide(color: AppColors.hairline, width: 0.5),
    ),
    items: [
      for (final tab in tabs)
        BottomNavigationBarItem(
          icon: AppIcon(tab.icon),
          activeIcon: AppIcon(tab.activeIcon),
          label: tab.label,
        ),
    ],
  );

  @override
  Widget buildMaterial(BuildContext context) => NavigationBar(
    selectedIndex: index,
    onDestinationSelected: _select,
    destinations: [
      for (final tab in tabs)
        NavigationDestination(
          icon: AppIcon(tab.icon),
          selectedIcon: AppIcon(tab.activeIcon),
          label: tab.label,
        ),
    ],
  );
}
