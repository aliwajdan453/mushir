import 'dart:async';
import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:movies_app/core/design_system/components/app_choice_section.dart';
import 'package:movies_app/core/design_system/components/app_dialog.dart';
import 'package:movies_app/core/design_system/components/app_menu_button.dart';
import 'package:movies_app/core/design_system/components/app_message.dart';
import 'package:movies_app/core/design_system/components/app_sheet.dart';
import 'package:movies_app/core/design_system/components/pressable.dart';
import 'package:movies_app/core/design_system/foundations/app_icons.dart';
import 'package:movies_app/core/design_system/foundations/app_space.dart';
import 'package:movies_app/core/design_system/foundations/app_theme.dart';
import 'package:movies_app/core/router/overlay_navigation.dart';
import 'package:movies_app/shared/titles/widgets/rating_sheet.dart';

const _platforms = TargetPlatformVariant({
  TargetPlatform.iOS,
  TargetPlatform.android,
});

bool get _ios => defaultTargetPlatform == TargetPlatform.iOS;

late BuildContext _ctx;

Future<void> _pump(
  WidgetTester tester, {
  Widget body = const SizedBox.shrink(),
  double textScale = 1,
}) {
  return tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: Scaffold(
        body: Builder(
          builder: (context) {
            _ctx = context;
            return body;
          },
        ),
      ),
    ),
  );
}

// Material caps bottom sheets at 640.
double _sheetWidth(WidgetTester tester) {
  final width = tester.view.physicalSize.width / tester.view.devicePixelRatio;
  return _ios ? width : math.min(width, 640);
}

const _sheetBody = Key('sheet-body');

Widget _sheetBuilder(BuildContext context, ScrollController _) =>
    GestureDetector(
      key: _sheetBody,
      behavior: HitTestBehavior.opaque,
      onTap: () => context.dismissOverlay<int>(7),
      child: const SizedBox(height: 200, width: double.infinity),
    );

void main() {
  testWidgets('confirm returns true, false and false on dismiss', (
    tester,
  ) async {
    await _pump(tester);
    for (final action in ['Delete', 'Cancel', null]) {
      final future = showAppConfirm(
        _ctx,
        title: 'Title',
        message: 'Message',
        confirmLabel: 'Delete',
        destructive: true,
      );
      await tester.pumpAndSettle();
      expect(
        find.byType(_ios ? CupertinoAlertDialog : AlertDialog),
        findsOneWidget,
      );
      if (action == null) {
        Navigator.of(_ctx, rootNavigator: true).pop();
      } else {
        await tester.tap(find.text(action));
      }
      await tester.pumpAndSettle();
      expect(await future, action == 'Delete');
    }
  }, variant: _platforms);

  testWidgets('message uses the native surface', (tester) async {
    await _pump(tester);
    showAppMessage(_ctx, 'First');
    showAppMessage(_ctx, 'Second');
    await tester.pumpAndSettle();
    if (_ios) {
      expect(find.byType(CupertinoAlertDialog), findsOneWidget);
      expect(find.text('First'), findsOneWidget);
      expect(find.text('Second'), findsNothing);
      await tester.tap(find.byKey(const Key('message-ok')));
      await tester.pumpAndSettle();
      expect(find.byType(CupertinoAlertDialog), findsNothing);
      showAppMessage(_ctx, 'Third');
      await tester.pumpAndSettle();
      expect(find.text('Third'), findsOneWidget);
    } else {
      expect(find.byType(SnackBar), findsOneWidget);
      expect(find.text('Second'), findsOneWidget);
      clearAppMessages(_ctx);
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsNothing);
    }
  }, variant: _platforms);

  testWidgets('sheet returns its value and null on barrier tap', (
    tester,
  ) async {
    await _pump(tester);
    var future = showAppSheet<int>(_ctx, builder: _sheetBuilder);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(_sheetBody));
    await tester.pumpAndSettle();
    expect(await future, 7);

    future = showAppSheet<int>(_ctx, builder: _sheetBuilder);
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();
    expect(find.byKey(_sheetBody), findsNothing);
    expect(await future, isNull);
  }, variant: _platforms);

  testWidgets('content sheet gives a narrow child the full width', (
    tester,
  ) async {
    await _pump(tester);
    unawaited(
      showAppSheet<void>(
        _ctx,
        builder: (_, _) => const Center(
          key: _sheetBody,
          heightFactor: 1,
          child: SizedBox(width: 80, height: 80),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final surface = find.ancestor(
      of: find.byKey(_sheetBody),
      matching: find.byType(Material),
    );
    expect(tester.getSize(surface.first).width, _sheetWidth(tester));
  }, variant: _platforms);

  testWidgets('large sheet shows the page header and slivers', (tester) async {
    await _pump(tester);
    unawaited(
      showAppSheet<void>(
        _ctx,
        size: AppSheetSize.large,
        builder: (context, controller) => AppSheetPage(
          title: 'Filter',
          controller: controller,
          trailing: const Text('Done'),
          slivers: const [SliverToBoxAdapter(child: Text('Body'))],
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Filter'), findsOneWidget);
    expect(find.text('Body'), findsOneWidget);
    final title = tester.getCenter(find.text('Filter')).dx;
    final screen = tester.getSize(find.byType(MaterialApp)).width / 2;
    if (_ios) {
      expect(title, closeTo(screen, 1));
    } else {
      expect(title, lessThan(screen));
    }
  }, variant: _platforms);

  testWidgets('ios content sheet springs back and flicks closed', (
    tester,
  ) async {
    if (!_ios) return;
    await _pump(tester);
    final future = showAppSheet<int>(_ctx, builder: _sheetBuilder);
    await tester.pumpAndSettle();
    final rest = tester.getTopLeft(find.byKey(_sheetBody)).dy;

    final small = await tester.startGesture(
      tester.getCenter(find.byKey(_sheetBody)),
    );
    await small.moveBy(const Offset(0, 20));
    await small.moveBy(const Offset(0, 40));
    await tester.pump();
    expect(tester.getTopLeft(find.byKey(_sheetBody)).dy, closeTo(rest + 40, 1));
    await small.up();
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.byKey(_sheetBody)).dy, closeTo(rest, 0.5));

    final up = await tester.startGesture(
      tester.getCenter(find.byKey(_sheetBody)),
    );
    await up.moveBy(const Offset(0, -20));
    await up.moveBy(const Offset(0, -200));
    await tester.pump();
    expect(
      tester.getTopLeft(find.byKey(_sheetBody)).dy,
      greaterThan(rest - 200),
    );
    await up.up();
    await tester.pumpAndSettle();

    await tester.fling(find.byKey(_sheetBody), const Offset(0, 120), 3000);
    await tester.pumpAndSettle();
    expect(find.byKey(_sheetBody), findsNothing);
    expect(await future, isNull);
  }, variant: _platforms);

  testWidgets('menu selects once', (tester) async {
    final picked = <String>[];
    await _pump(
      tester,
      body: Center(
        child: AppMenuButton<String>(
          icon: AppIcons.more,
          tooltip: 'Options',
          onSelected: picked.add,
          items: const [
            AppMenuItem(value: 'a', label: 'Redo'),
            AppMenuItem(value: 'b', label: 'Remove', destructive: true),
          ],
        ),
      ),
    );
    expect(
      find.byType(_ios ? CupertinoMenuAnchor : PopupMenuButton<String>),
      findsOneWidget,
    );
    await tester.tap(find.byType(AppMenuButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();
    expect(picked, ['b']);
    expect(find.text('Remove'), findsNothing);
  }, variant: _platforms);

  testWidgets('menu button tap target is at least 44 pt', (tester) async {
    if (!_ios) return;
    await _pump(
      tester,
      body: Center(
        child: AppMenuButton<String>(
          icon: AppIcons.more,
          tooltip: 'Options',
          onSelected: (_) {},
          items: const [AppMenuItem(value: 'a', label: 'Redo')],
        ),
      ),
    );
    final size = tester.getSize(
      find.descendant(
        of: find.byType(AppMenuButton<String>),
        matching: find.byType(Pressable),
      ),
    );
    expect(size.width, greaterThanOrEqualTo(AppSpace.minTarget));
    expect(size.height, greaterThanOrEqualTo(AppSpace.minTarget));
  }, variant: _platforms);

  testWidgets('choice section selects', (tester) async {
    final picked = <String>[];
    await _pump(
      tester,
      body: SingleChildScrollView(
        child: AppChoiceSection<String>(
          header: 'Sort',
          keyPrefix: 'sort',
          selected: 'a',
          onChanged: picked.add,
          choices: const [AppChoice('a', 'Alpha'), AppChoice('b', 'Beta')],
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('sort-a')));
    await tester.tap(find.byKey(const ValueKey('sort-b')));
    await tester.pump();
    expect(picked, ['b']);
  }, variant: _platforms);

  testWidgets('2x text fits 375x667', (tester) async {
    tester.view.physicalSize = const Size(375, 667);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await _pump(
      tester,
      textScale: 2,
      body: SingleChildScrollView(
        child: AppChoiceSection<String>(
          header: 'Sort by',
          selected: 'a',
          onChanged: (_) {},
          choices: const [
            AppChoice('a', 'Recently watched'),
            AppChoice('b', 'Highest rated'),
          ],
        ),
      ),
    );
    expect(tester.takeException(), isNull);

    unawaited(
      showRatingSheet(
        _ctx,
        title: 'A fairly long title here',
        rating: 3,
        review: null,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Rate this title'), findsOneWidget);
    expect(tester.takeException(), isNull);
    Navigator.of(_ctx, rootNavigator: true).pop();
    await tester.pumpAndSettle();

    unawaited(
      showAppConfirm(
        _ctx,
        title: 'Remove this title from your library',
        message: 'This cannot be undone and it is a long message.',
        confirmLabel: 'Remove',
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }, variant: _platforms);
}
