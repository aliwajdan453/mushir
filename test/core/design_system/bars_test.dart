import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:movies_app/core/design_system/components/app_overlay_bar.dart';
import 'package:movies_app/core/design_system/components/app_sliver_page.dart';
import 'package:movies_app/core/design_system/components/app_tab_bar.dart';
import 'package:movies_app/core/design_system/components/app_top_bar.dart';
import 'package:movies_app/core/design_system/foundations/app_icons.dart';
import 'package:movies_app/core/design_system/foundations/app_space.dart';
import 'package:movies_app/core/design_system/foundations/app_theme.dart';

const _variant = TargetPlatformVariant({
  TargetPlatform.iOS,
  TargetPlatform.android,
});

bool get _ios => defaultTargetPlatform == TargetPlatform.iOS;

Widget _app(Widget home, {double scale = 1}) => MaterialApp(
  theme: buildAppTheme(),
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
    child: child!,
  ),
  home: home,
);

SliverList _rows(int n) => SliverList.builder(
  itemCount: n,
  itemBuilder: (context, i) =>
      SizedBox(height: 60, child: Text('row $i', key: ValueKey('row$i'))),
);

const _searchKey = ValueKey('search');
const _pinKey = ValueKey('pin');

Widget _page({ScrollController? controller, int rows = 40}) => Scaffold(
  body: AppSliverPage(
    title: 'Library',
    controller: controller,
    actions: const [SizedBox(width: 44, height: 44)],
    search: const ColoredBox(
      key: _searchKey,
      color: Color(0xFFFF0000),
      child: SizedBox(height: 44),
    ),
    pinned: const SizedBox(key: _pinKey, height: 48, child: Text('PIN')),
    slivers: [_rows(rows)],
  ),
);

double _titleY(WidgetTester tester) {
  final texts = find.text('Library');
  var max = -1.0;
  for (var i = 0; i < texts.evaluate().length; i++) {
    final y = tester.getTopLeft(texts.at(i)).dy;
    if (y > max) max = y;
  }
  return max;
}

void main() {
  void useSmallScreen(WidgetTester tester) {
    tester.view.physicalSize = const Size(375, 667);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  testWidgets('builds the native widget types', (tester) async {
    useSmallScreen(tester);
    await tester.pumpWidget(
      _app(
        Scaffold(
          appBar: const AppTopBar(title: 'Top'),
          body: _page(),
          bottomNavigationBar: AppTabBar(
            tabs: const [
              AppTab(
                label: 'A',
                icon: AppIcons.discover,
                activeIcon: AppIcons.discoverFilled,
              ),
              AppTab(
                label: 'B',
                icon: AppIcons.library,
                activeIcon: AppIcons.libraryFilled,
              ),
            ],
            index: 0,
            onTap: (_) {},
          ),
        ),
      ),
    );
    expect(
      find.byType(CupertinoSliverNavigationBar),
      _ios ? findsOneWidget : findsNothing,
    );
    expect(find.byType(SliverAppBar), _ios ? findsNothing : findsOneWidget);
    expect(
      find.byType(CupertinoNavigationBar),
      _ios ? findsOneWidget : findsNothing,
    );
    expect(find.byType(CupertinoTabBar), _ios ? findsOneWidget : findsNothing);
    expect(find.byType(NavigationBar), _ios ? findsNothing : findsOneWidget);
  }, variant: _variant);

  testWidgets('large title collapses, pinned stays, search scrolls away', (
    tester,
  ) async {
    useSmallScreen(tester);
    await tester.pumpWidget(_app(_page()));
    final before = _titleY(tester);
    expect(find.byKey(_searchKey).hitTestable(), findsOneWidget);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(_titleY(tester), lessThan(before));
    expect(find.text('PIN'), findsOneWidget);
    expect(tester.getTopLeft(find.text('PIN')).dy, lessThan(130));
    expect(find.byKey(_searchKey).hitTestable(), findsNothing);
  }, variant: _variant);

  testWidgets('bottom inset is applied after the last sliver', (tester) async {
    useSmallScreen(tester);
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _app(
        Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(padding: const EdgeInsets.only(bottom: 80)),
            child: _page(controller: controller, rows: 10),
          ),
        ),
      ),
    );
    controller.jumpTo(controller.position.maxScrollExtent);
    await tester.pump();
    final bottom = tester.getBottomLeft(find.byKey(const ValueKey('row9'))).dy;
    expect(bottom, lessThanOrEqualTo(667 - 80 + 0.5));
  }, variant: _variant);

  testWidgets('title-less page keeps a small bar with actions', (tester) async {
    useSmallScreen(tester);
    await tester.pumpWidget(
      _app(
        Scaffold(
          body: AppSliverPage(
            actions: const [Text('act')],
            slivers: [_rows(5)],
          ),
        ),
      ),
    );
    expect(find.text('act'), findsOneWidget);
    expect(find.byType(CupertinoSliverNavigationBar), findsNothing);
  }, variant: _variant);

  testWidgets('overlay bar title fades in past the reveal offset', (
    tester,
  ) async {
    useSmallScreen(tester);
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _app(
        Scaffold(
          body: Stack(
            children: [
              ListView(
                controller: controller,
                children: const [SizedBox(height: 3000)],
              ),
              AppOverlayBar(
                scroll: controller,
                revealOffset: 100,
                title: 'Heat',
              ),
            ],
          ),
        ),
      ),
    );
    List<double> opacities() => tester
        .widgetList<FadeTransition>(
          find.descendant(
            of: find.byType(AppOverlayBar),
            matching: find.byType(FadeTransition),
          ),
        )
        .map((f) => f.opacity.value)
        .toList();
    expect(opacities(), everyElement(0.0));
    expect(find.byType(BackdropFilter), findsNothing);
    controller.jumpTo(116);
    await tester.pump();
    expect(opacities(), everyElement(closeTo(0.5, 0.01)));
    expect(find.byType(BackdropFilter), _ios ? findsOneWidget : findsNothing);
    controller.jumpTo(200);
    await tester.pump();
    expect(opacities(), everyElement(1.0));
  }, variant: _variant);

  testWidgets('overlay status bar fade reverses the reveal', (tester) async {
    useSmallScreen(tester);
    final controller = ScrollController();
    addTearDown(controller.dispose);
    Future<void> pumpBar({required bool fade}) => tester.pumpWidget(
      _app(
        Scaffold(
          body: Stack(
            children: [
              ListView(
                controller: controller,
                children: const [SizedBox(height: 3000)],
              ),
              AppOverlayBar(
                scroll: controller,
                revealOffset: 100,
                title: 'Heat',
                statusBarFade: fade,
              ),
            ],
          ),
        ),
      ),
    );
    final fadeFinder = find.descendant(
      of: find.byType(AppOverlayBar),
      matching: find.byWidgetPredicate(
        (w) =>
            w is DecoratedBox &&
            w.decoration is BoxDecoration &&
            (w.decoration as BoxDecoration).gradient != null,
      ),
    );
    double opacity() => tester
        .widget<FadeTransition>(
          find
              .ancestor(of: fadeFinder, matching: find.byType(FadeTransition))
              .first,
        )
        .opacity
        .value;
    await pumpBar(fade: false);
    expect(fadeFinder, findsNothing);
    await pumpBar(fade: true);
    expect(opacity(), 1.0);
    controller.jumpTo(116);
    await tester.pump();
    expect(opacity(), closeTo(0.5, 0.01));
    controller.jumpTo(200);
    await tester.pump();
    expect(opacity(), 0.0);
  }, variant: _variant);

  testWidgets('overlay back button pops the route', (tester) async {
    useSmallScreen(tester);
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _app(
        Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => Scaffold(
                  body: Stack(
                    children: [
                      ListView(controller: controller),
                      AppOverlayBar(
                        scroll: controller,
                        revealOffset: 100,
                        title: 'Heat',
                      ),
                    ],
                  ),
                ),
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    final back = find.byKey(const ValueKey('detail-back'));
    expect(back, findsOneWidget);
    expect(tester.getSize(back).width, greaterThanOrEqualTo(44));
    await tester.tap(back);
    await tester.pumpAndSettle();
    expect(back, findsNothing);
    expect(find.text('open'), findsOneWidget);
  }, variant: _variant);

  testWidgets('two pages in an IndexedStack survive a route push', (
    tester,
  ) async {
    useSmallScreen(tester);
    await tester.pumpWidget(
      _app(
        Scaffold(
          body: IndexedStack(
            children: [
              AppSliverPage(title: 'One', slivers: [_rows(5)]),
              AppSliverPage(title: 'Two', slivers: [_rows(5)]),
            ],
          ),
        ),
      ),
    );
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    unawaited(
      navigator.push(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('pushed')),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('pushed'), findsOneWidget);
    expect(tester.takeException(), isNull);
  }, variant: _variant);

  testWidgets('bar controls sit on the page margin with a gap below', (
    tester,
  ) async {
    const middle = ValueKey('middle');
    const body = ValueKey('body');
    await tester.pumpWidget(
      _app(
        const Scaffold(
          appBar: AppTopBar(
            middle: SizedBox(key: middle, width: double.infinity, height: 44),
          ),
          body: SizedBox.expand(key: body),
        ),
      ),
    );
    final width = tester.getSize(find.byType(Scaffold)).width;
    final control = tester.getRect(find.byKey(middle));
    expect(control.left, AppSpace.page);
    expect(control.right, width - AppSpace.page);
    expect(
      tester.getRect(find.byKey(body)).top - control.bottom,
      greaterThanOrEqualTo(AppSpace.s8),
    );
  }, variant: _variant);

  testWidgets('trailing actions end on the page margin', (tester) async {
    const action = ValueKey('action');
    const box = SizedBox(key: action, width: 44, height: 44);
    for (final page in [
      const Scaffold(
        appBar: AppTopBar(middle: Text('Model'), actions: [box]),
      ),
      const Scaffold(
        body: AppSliverPage(title: 'Page', actions: [box], slivers: []),
      ),
    ]) {
      await tester.pumpWidget(_app(page));
      await tester.pumpAndSettle();
      final width = tester.getSize(find.byType(Scaffold)).width;
      expect(tester.getRect(find.byKey(action)).right, width - AppSpace.page);
    }
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('2x text scale at 375x667 does not overflow', (tester) async {
    useSmallScreen(tester);
    await tester.pumpWidget(
      _app(
        Scaffold(
          appBar: const AppTopBar(
            middle: SizedBox(width: 320, height: 32),
            actions: [SizedBox(width: 44, height: 44)],
          ),
          body: _page(),
          bottomNavigationBar: AppTabBar(
            tabs: const [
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
            ],
            index: 1,
            onTap: (_) {},
          ),
        ),
        scale: 2,
      ),
    );
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }, variant: _variant);

  testWidgets('tab bar reports taps on the active tab', (tester) async {
    useSmallScreen(tester);
    final taps = <int>[];
    await tester.pumpWidget(
      _app(
        Scaffold(
          bottomNavigationBar: AppTabBar(
            tabs: const [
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
            ],
            index: 0,
            onTap: taps.add,
          ),
        ),
      ),
    );
    await tester.tap(find.text('Discover'));
    await tester.tap(find.text('Library'));
    expect(taps, [0, 1]);
  }, variant: _variant);
}
