import 'package:material_ui/material_ui.dart';

import '../core/design_system/components/app_tab_bar.dart';
import '../core/design_system/foundations/app_icons.dart';
import '../core/design_system/foundations/app_motion.dart';
import '../modules/ask_ai/views/ask_ai_page.dart';
import '../modules/discover/views/discover_page.dart';
import '../modules/library/views/library_page.dart';
import '../modules/my_list/views/my_list_page.dart';

const _discoverIndex = 0;
const _libraryIndex = 1;
const _myListIndex = 2;
const _askAiIndex = 3;

const _tabs = [
  AppTab(
    label: 'Discover',
    icon: AppIcons.discover,
    activeIcon: AppIcons.discoverFilled,
  ),
  AppTab(
    label: 'Library',
    icon: AppIcons.library,
    activeIcon: AppIcons.libraryFilled,
  ),
  AppTab(
    label: 'My List',
    icon: AppIcons.myList,
    activeIcon: AppIcons.myListFilled,
  ),
  AppTab(
    label: 'Ask AI',
    icon: AppIcons.askAi,
    activeIcon: AppIcons.askAiFilled,
  ),
];

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  final _libraryScroll = ScrollController();
  final _myListScroll = ScrollController();
  final _askAiScroll = ScrollController();
  int _index = _discoverIndex;

  @override
  void dispose() {
    _libraryScroll.dispose();
    _myListScroll.dispose();
    _askAiScroll.dispose();
    super.dispose();
  }

  void _openLibrary() => setState(() => _index = _libraryIndex);

  ScrollController? get _visibleScroll => switch (_index) {
    _libraryIndex => _libraryScroll,
    _myListIndex => _myListScroll,
    _askAiIndex => _askAiScroll,
    _ => null,
  };

  void _onTab(int next) {
    if (next == _index) _scrollToTop(_visibleScroll);
    setState(() => _index = next);
  }

  void _scrollToTop(ScrollController? scroll) {
    if (scroll == null || !scroll.hasClients) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      scroll.jumpTo(0);
      return;
    }
    scroll.animateTo(0, duration: AppMotion.medium, curve: AppMotion.curve);
  }

  @override
  Widget build(BuildContext context) {
    // The Scaffold's status bar tap scrolls the visible scrollable tab only.
    final scaffold = Scaffold(
      extendBody: true,
      resizeToAvoidBottomInset: _index != _discoverIndex,
      body: IndexedStack(
        index: _index,
        children: [
          PrimaryScrollController.none(
            child: DiscoverPage(onOpenLibrary: _openLibrary),
          ),
          PrimaryScrollController(
            controller: _libraryScroll,
            child: const LibraryPage(),
          ),
          PrimaryScrollController(
            controller: _myListScroll,
            child: const MyListPage(),
          ),
          PrimaryScrollController(
            controller: _askAiScroll,
            child: const AskAiPage(),
          ),
        ],
      ),
      bottomNavigationBar: AppTabBar(
        key: const ValueKey('home-nav'),
        tabs: _tabs,
        index: _index,
        onTap: _onTab,
      ),
    );
    final visible = _visibleScroll;
    return visible == null
        ? PrimaryScrollController.none(child: scaffold)
        : PrimaryScrollController(controller: visible, child: scaffold);
  }
}
