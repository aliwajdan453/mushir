import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:movies_app/core/design_system/foundations/app_theme.dart';
import 'package:movies_app/modules/ask_ai/widgets/thinking_indicator.dart';

const _variant = TargetPlatformVariant({
  TargetPlatform.iOS,
  TargetPlatform.android,
});

Future<void> _pump(
  WidgetTester tester, {
  String label = 'Thinking',
  double? progress,
  bool reduced = false,
  bool offstage = false,
  double scale = 1,
  double width = 360,
}) {
  final child = ThinkingIndicator(label: label, progress: progress);
  return tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(),
      builder: (context, app) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          disableAnimations: reduced,
          textScaler: TextScaler.linear(scale),
        ),
        child: app!,
      ),
      home: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: width,
            child: TickerMode(enabled: !offstage, child: child),
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('shows the label and animates', (tester) async {
    await _pump(tester);
    expect(find.text('Thinking'), findsOneWidget);
    expect(
      find.text('%', findRichText: true, skipOffstage: false),
      findsNothing,
    );
    expect(tester.binding.transientCallbackCount, greaterThan(0));
    await tester.pump(const Duration(milliseconds: 600));
    expect(tester.takeException(), isNull);
  }, variant: _variant);

  testWidgets('progress shows percent in tabular figures', (tester) async {
    await _pump(tester, label: 'Downloading', progress: 0.42);
    final percent = tester.widget<Text>(find.text('42%'));
    expect(
      percent.style?.fontFeatures,
      contains(const FontFeature.tabularFigures()),
    );
  }, variant: _variant);

  testWidgets('bar moves with a spring from its current value', (tester) async {
    await _pump(tester, label: 'Downloading', progress: 0.2);
    await _pump(tester, label: 'Downloading', progress: 0.8);
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('80%'), findsOneWidget);
    expect(tester.binding.transientCallbackCount, greaterThan(0));
    await tester.pump(const Duration(seconds: 3));
    expect(tester.takeException(), isNull);
  }, variant: _variant);

  testWidgets('label change cross-fades', (tester) async {
    await _pump(tester, label: 'Loading Qwen3 0.6B');
    await _pump(tester);
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Loading Qwen3 0.6B'), findsOneWidget);
    expect(find.text('Thinking'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Loading Qwen3 0.6B'), findsNothing);
  }, variant: _variant);

  testWidgets('reduced motion: static label, no ticker', (tester) async {
    await _pump(tester, reduced: true, progress: 0.3);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Thinking'), findsOneWidget);
    expect(find.byType(ShaderMask), findsNothing);
    expect(tester.binding.transientCallbackCount, 0);
    await _pump(tester, reduced: true, progress: 0.9);
    await tester.pump(const Duration(seconds: 1));
    expect(tester.binding.transientCallbackCount, 0);
  }, variant: _variant);

  testWidgets('no ticker runs while offstage', (tester) async {
    await _pump(tester, offstage: true, progress: 0.5);
    await tester.pump(const Duration(seconds: 1));
    expect(tester.binding.transientCallbackCount, 0);
  }, variant: _variant);

  testWidgets('announces the label once, not the percent', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, label: 'Downloading', progress: 0.1);
    expect(find.bySemanticsLabel('Downloading'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('%')), findsNothing);
    await _pump(tester, label: 'Downloading', progress: 0.5);
    await tester.pump(const Duration(seconds: 1));
    expect(find.bySemanticsLabel('Downloading'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('%')), findsNothing);
    handle.dispose();
  }, variant: _variant);

  testWidgets('repaints stay inside a boundary', (tester) async {
    await _pump(tester, progress: 0.5);
    expect(
      find.descendant(
        of: find.byType(ThinkingIndicator),
        matching: find.byType(RepaintBoundary),
      ),
      findsWidgets,
    );
  }, variant: _variant);

  testWidgets('no overflow at text scale 2 and 300pt', (tester) async {
    await _pump(
      tester,
      label: 'Loading Qwen3 0.6B on this device',
      progress: 0.42,
      scale: 2,
      width: 300,
    );
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull);
  }, variant: _variant);
}
