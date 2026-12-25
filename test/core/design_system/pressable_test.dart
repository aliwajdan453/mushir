import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:movies_app/core/design_system/components/pressable.dart';

const _key = Key('target');

Widget _app({
  required TargetPlatform platform,
  required VoidCallback onTap,
  BorderRadius? inkRadius,
  bool reduceMotion = false,
}) {
  return MaterialApp(
    theme: ThemeData(platform: platform),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
      child: child!,
    ),
    home: Scaffold(
      body: Center(
        child: Pressable(
          onTap: onTap,
          semanticLabel: 'target',
          inkRadius: inkRadius,
          child: const SizedBox(key: _key, width: 100, height: 100),
        ),
      ),
    ),
  );
}

double _scale(WidgetTester tester) => tester
    .widget<ScaleTransition>(
      find.descendant(
        of: find.byType(Pressable),
        matching: find.byType(ScaleTransition),
      ),
    )
    .scale
    .value;

void main() {
  const platforms = TargetPlatformVariant({
    TargetPlatform.iOS,
    TargetPlatform.android,
  });

  testWidgets('scales on touch down and returns on release', (tester) async {
    final platform = defaultTargetPlatform;
    await tester.pumpWidget(_app(platform: platform, onTap: () {}));
    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(_key)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(_scale(tester), lessThan(1));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(_scale(tester), closeTo(1, 1e-3));
  }, variant: platforms);

  testWidgets('fires onTap once without ink', (tester) async {
    final platform = defaultTargetPlatform;
    var taps = 0;
    await tester.pumpWidget(_app(platform: platform, onTap: () => taps++));
    await tester.tap(find.byKey(_key));
    await tester.pumpAndSettle();
    expect(taps, 1);
  }, variant: platforms);

  testWidgets('fires onTap once with inkRadius', (tester) async {
    final platform = defaultTargetPlatform;
    var taps = 0;
    await tester.pumpWidget(
      _app(
        platform: platform,
        onTap: () => taps++,
        inkRadius: BorderRadius.circular(12),
      ),
    );
    await tester.tap(find.byKey(_key));
    await tester.pumpAndSettle();
    expect(taps, 1);
    expect(
      find.byType(InkWell),
      platform == TargetPlatform.android ? findsOneWidget : findsNothing,
    );
  }, variant: platforms);

  testWidgets('does not scale under reduced motion', (tester) async {
    final platform = defaultTargetPlatform;
    await tester.pumpWidget(
      _app(platform: platform, onTap: () {}, reduceMotion: true),
    );
    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(_key)),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(_scale(tester), 1);
    await gesture.up();
  }, variant: platforms);
}
