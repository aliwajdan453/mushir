import 'package:material_ui/material_ui.dart';

import '../core/design_system/foundations/app_colors.dart';
import '../modules/discover/views/discover_page.dart';
import '../modules/library/views/library_page.dart';
import '../modules/my_list/views/my_list_page.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: [
          DiscoverPage(onOpenLibrary: () => setState(() => _index = 1)),
          const LibraryPage(),
          const MyListPage(),
        ],
      ),
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(
          border: Border(
            top: BorderSide(color: AppColors.hairline, width: 0.5),
          ),
        ),
        child: NavigationBar(
          key: const ValueKey('home-nav'),
          selectedIndex: _index,
          onDestinationSelected: (i) => setState(() => _index = i),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.style_outlined),
              selectedIcon: Icon(Icons.style),
              label: 'Discover',
            ),
            NavigationDestination(
              icon: Icon(Icons.grid_view_outlined),
              selectedIcon: Icon(Icons.grid_view_rounded),
              label: 'Library',
            ),
            NavigationDestination(
              icon: Icon(Icons.bookmarks_outlined),
              selectedIcon: Icon(Icons.bookmarks_rounded),
              label: 'My List',
            ),
          ],
        ),
      ),
    );
  }
}
