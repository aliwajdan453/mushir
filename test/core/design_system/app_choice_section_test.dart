import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:movies_app/core/design_system/components/app_choice_section.dart';
import 'package:movies_app/core/design_system/components/pressable.dart';
import 'package:movies_app/core/design_system/foundations/app_icons.dart';
import 'package:movies_app/core/design_system/foundations/app_space.dart';
import 'package:movies_app/core/design_system/foundations/app_theme.dart';

const _platforms = TargetPlatformVariant({
  TargetPlatform.iOS,
  TargetPlatform.android,
});

Future<void> _pump(
  WidgetTester tester,
  List<AppChoice<String>> choices, {
  List<String>? picked,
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
        body: SingleChildScrollView(
          child: AppChoiceSection<String>(
            header: 'Models',
            keyPrefix: 'row',
            selected: 'a',
            onChanged: (v) => picked?.add(v),
            choices: choices,
          ),
        ),
      ),
    ),
  );
}

AppChoiceAction _action(VoidCallback? onPressed) => AppChoiceAction(
  icon: AppIcons.trash,
  semanticLabel: 'Delete',
  onPressed: onPressed,
  key: const ValueKey('act'),
);

void main() {
  testWidgets('action fires without selecting', (tester) async {
    final picked = <String>[];
    var fired = 0;
    await _pump(tester, [
      AppChoice('a', 'Alpha', action: _action(() => fired++)),
      AppChoice('b', 'Beta', action: _action(() => fired++)),
    ], picked: picked);
    await tester.tap(find.byKey(const ValueKey('act')).last);
    await tester.pump();
    expect(fired, 1);
    expect(picked, isEmpty);
  }, variant: _platforms);

  testWidgets('row selects without firing action', (tester) async {
    final picked = <String>[];
    var fired = 0;
    await _pump(tester, [
      AppChoice('a', 'Alpha', action: _action(() => fired++)),
      AppChoice('b', 'Beta', action: _action(() => fired++)),
    ], picked: picked);
    await tester.tap(find.text('Beta'));
    await tester.pump();
    expect(picked, ['b']);
    expect(fired, 0);
  }, variant: _platforms);

  testWidgets('disabled action does nothing', (tester) async {
    final picked = <String>[];
    await _pump(tester, [
      const AppChoice('a', 'Alpha'),
      AppChoice('b', 'Beta', action: _action(null)),
    ], picked: picked);
    await tester.tap(find.byKey(const ValueKey('act')));
    await tester.pump();
    expect(picked, isEmpty);
  }, variant: _platforms);

  testWidgets('row and action are separate semantics nodes', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, [
      AppChoice('a', 'Alpha', action: _action(() {})),
      AppChoice('b', 'Beta', action: _action(null)),
    ]);
    expect(
      tester.getSemantics(find.byKey(const ValueKey('act')).first),
      matchesSemantics(
        label: 'Delete',
        isButton: true,
        isEnabled: true,
        hasEnabledState: true,
        hasTapAction: true,
      ),
    );
    final disabled = tester.getSemantics(
      find.byKey(const ValueKey('act')).last,
    );
    expect(disabled.label, 'Delete');
    expect(
      // ignore: deprecated_member_use
      disabled.hasFlag(SemanticsFlag.hasEnabledState) &&
          // ignore: deprecated_member_use
          !disabled.hasFlag(SemanticsFlag.isEnabled),
      isTrue,
    );
    expect(find.bySemanticsLabel('Alpha'), findsWidgets);
    final row = tester.getSemantics(find.text('Alpha'));
    expect(row.label.contains('Delete'), isFalse);
    handle.dispose();
  }, variant: _platforms);

  testWidgets('action tap size is at least 44', (tester) async {
    await _pump(tester, [AppChoice('a', 'Alpha', action: _action(() {}))]);
    final size = tester.getSize(find.byKey(const ValueKey('act')));
    expect(size.width, greaterThanOrEqualTo(AppSpace.minTarget));
    expect(size.height, greaterThanOrEqualTo(AppSpace.minTarget));
  }, variant: _platforms);

  testWidgets('check keeps its x and row height is unchanged', (tester) async {
    await _pump(tester, [
      AppChoice('a', 'Alpha', action: _action(() {})),
      AppChoice('b', 'Beta', action: _action(() {})),
      const AppChoice('c', 'Gamma'),
    ]);
    final heights = [
      for (final k in ['a', 'b', 'c'])
        tester.getSize(find.byKey(ValueKey('row-$k'))).height,
    ];
    expect(heights[0], heights[1]);
    expect(heights[0], heights[2]);
    final actionRight = tester.getRect(find.byKey(const ValueKey('act')).first);
    final checkX = tester.getCenter(find.byType(Icon).first).dx;
    expect(checkX, lessThan(actionRight.left));
    await tester.pumpWidget(const SizedBox());
    await _pump(tester, [
      AppChoice('a', 'Alpha', action: _action(() {})),
      AppChoice('b', 'Beta', action: _action(() {})),
    ]);
    final first = tester.getCenter(find.byType(Icon).first).dx;
    expect(first, checkX);
  }, variant: _platforms);

  testWidgets('long label at 2x and 320 wide does not overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await _pump(tester, [
      AppChoice(
        'a',
        'A very long model name that must wrap onto several lines',
        detail: 'Downloaded, 1.2 GB',
        action: _action(() {}),
      ),
    ], textScale: 2);
    expect(tester.takeException(), isNull);
  }, variant: _platforms);

  testWidgets('no actions means no extra trailing widget', (tester) async {
    await _pump(tester, const [
      AppChoice('a', 'Alpha'),
      AppChoice('b', 'Beta'),
    ]);
    expect(find.byType(Pressable), findsNothing);
    expect(find.byKey(const ValueKey('act')), findsNothing);
    expect(
      find.byWidgetPredicate(
        (w) => w is SizedBox && w.width == AppSpace.minTarget,
      ),
      findsNothing,
    );
  }, variant: _platforms);
}
