import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../foundations/app_colors.dart';
import '../foundations/app_space.dart';
import '../foundations/app_text.dart';
import '../foundations/platform_widget.dart';
import 'app_bar_material.dart';

const _materialTitleInset = 16.0;
const _endPadding = EdgeInsetsDirectional.only(end: AppSpace.page);

/// Scrolling page with a native collapsing bar. Not a Scaffold.
class AppSliverPage extends PlatformWidget {
  const AppSliverPage({
    super.key,
    required this.slivers,
    this.title,
    this.actions = const [],
    this.search,
    this.intro,
    this.pinned,
    this.controller,
  });

  final String? title;
  final List<Widget> actions;
  final Widget? search;
  final Widget? intro;
  final Widget? pinned;
  final ScrollController? controller;
  final List<Widget> slivers;

  @override
  Widget buildCupertino(BuildContext context) => _PageScroll(
    controller: controller,
    slivers: [
      if (title == null)
        _SmallBar(actions: actions)
      else
        _CupertinoTitleBar(
          title: title!,
          actions: actions,
          search: search,
          hasPinned: pinned != null,
        ),
      if (intro != null) SliverToBoxAdapter(child: intro),
      if (pinned != null) _PinnedHeader(cupertino: true, child: pinned!),
      ...slivers,
      const _BottomInset(),
    ],
  );

  @override
  Widget buildMaterial(BuildContext context) => _PageScroll(
    controller: controller,
    slivers: [
      if (title == null)
        SliverAppBar(
          pinned: true,
          backgroundColor: AppColors.canvas,
          actions: actions.isEmpty ? null : [BarActions(actions)],
          actionsPadding: _endPadding,
        )
      else
        _MaterialTitleBar(title: title!, actions: actions),
      if (search != null)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpace.page,
              vertical: AppSpace.s8,
            ),
            child: search,
          ),
        ),
      if (intro != null) SliverToBoxAdapter(child: intro),
      if (pinned != null) _PinnedHeader(cupertino: false, child: pinned!),
      ...slivers,
      const _BottomInset(),
    ],
  );
}

class _PageScroll extends StatelessWidget {
  const _PageScroll({required this.controller, required this.slivers});

  final ScrollController? controller;
  final List<Widget> slivers;

  @override
  Widget build(BuildContext context) => CustomScrollView(
    controller: controller,
    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
    slivers: slivers,
  );
}

class _BottomInset extends StatelessWidget {
  const _BottomInset();

  @override
  Widget build(BuildContext context) => SliverToBoxAdapter(
    child: SizedBox(height: MediaQuery.paddingOf(context).bottom),
  );
}

class _SearchBottom extends StatelessWidget implements PreferredSizeWidget {
  const _SearchBottom({required this.search});

  final Widget search;

  @override
  Size get preferredSize => const Size.fromHeight(AppSpace.s48 + AppSpace.s8);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      AppSpace.page,
      0,
      AppSpace.page,
      AppSpace.s8,
    ),
    child: search,
  );
}

class _CupertinoTitleBar extends StatelessWidget {
  const _CupertinoTitleBar({
    required this.title,
    required this.actions,
    required this.search,
    required this.hasPinned,
  });

  final String title;
  final List<Widget> actions;
  final Widget? search;
  final bool hasPinned;

  @override
  Widget build(BuildContext context) => CupertinoSliverNavigationBar(
    // Moves the title from the native 16 pt inset to the page margin.
    largeTitle: Padding(
      padding: const EdgeInsets.only(left: AppSpace.s4),
      child: Text(title),
    ),
    middle: Text(title),
    alwaysShowMiddle: false,
    transitionBetweenRoutes: false,
    padding: const EdgeInsetsDirectional.only(end: AppSpace.page),
    stretch: true,
    border: hasPinned
        ? null
        : const Border(
            bottom: BorderSide(color: AppColors.hairline, width: 0.5),
          ),
    trailing: actions.isEmpty ? null : BarActions(actions),
    bottom: search == null ? null : _SearchBottom(search: search!),
    bottomMode: search == null ? null : NavigationBarBottomMode.automatic,
  );
}

class _MaterialTitleBar extends StatelessWidget {
  const _MaterialTitleBar({required this.title, required this.actions});

  final String title;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Theme(
      data: theme.copyWith(
        textTheme: theme.textTheme.copyWith(
          headlineMedium: AppText.largeTitle,
          titleLarge: AppText.heading,
        ),
      ),
      child: SliverAppBar.large(
        // Both title positions start 16 in; this moves them to the page margin.
        title: Padding(
          padding: const EdgeInsetsDirectional.only(
            start: AppSpace.page - _materialTitleInset,
          ),
          child: Text(title),
        ),
        actions: actions.isEmpty ? null : [BarActions(actions)],
        actionsPadding: _endPadding,
        backgroundColor: AppColors.canvas,
      ),
    );
  }
}

class _SmallBar extends StatelessWidget {
  const _SmallBar({required this.actions});

  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => PinnedHeaderSliver(
    child: BarHairline(
      child: BarBlur(
        child: SafeArea(
          bottom: false,
          child: SizedBox(
            height: AppSpace.s48,
            child: Padding(
              padding: _endPadding,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [if (actions.isNotEmpty) BarActions(actions)],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _PinnedHeader extends StatelessWidget {
  const _PinnedHeader({required this.cupertino, required this.child});

  final bool cupertino;
  final Widget child;

  @override
  Widget build(BuildContext context) => PinnedHeaderSliver(
    child: cupertino
        ? BarHairline(child: BarBlur(child: child))
        : ColoredBox(color: AppColors.canvas, child: child),
  );
}
