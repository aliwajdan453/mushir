import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:movies_app/core/design_system/components/size_fade.dart';
import 'package:movies_app/core/design_system/foundations/app_motion.dart';

Widget _host(Widget? child, {bool disableAnimations = false}) {
  return MaterialApp(
    home: MediaQuery(
      data: MediaQueryData(disableAnimations: disableAnimations),
      child: Align(
        alignment: Alignment.topLeft,
        child: SizeFade(child: child),
      ),
    ),
  );
}

const _box = SizedBox(key: ValueKey('box'), height: 80, width: 50);

double _height(WidgetTester tester) =>
    tester.getSize(find.byType(SizeFade)).height;

void main() {
  testWidgets('the first build is at full size without animating', (
    tester,
  ) async {
    await tester.pumpWidget(_host(_box));
    expect(_height(tester), 80);
  });

  testWidgets('a child grows to full height and shrinks back to zero', (
    tester,
  ) async {
    await tester.pumpWidget(_host(null));
    expect(_height(tester), 0);
    await tester.pumpWidget(_host(_box));
    await tester.pump(const Duration(milliseconds: 100));
    expect(_height(tester), inExclusiveRange(0, 80));
    await tester.pumpAndSettle();
    expect(_height(tester), 80);

    await tester.pumpWidget(_host(null));
    await tester.pump(const Duration(milliseconds: 100));
    expect(_height(tester), inExclusiveRange(0, 80));
    await tester.pumpAndSettle();
    expect(_height(tester), 0);
  });

  testWidgets('the enter curve applies once and the exit is below half', (
    tester,
  ) async {
    const half = Duration(milliseconds: 140);
    await tester.pumpWidget(_host(null));
    await tester.pumpWidget(_host(_box));
    await tester.pump(half);
    expect(_height(tester), closeTo(80 * AppMotion.curve.transform(0.5), 3));
    await tester.pumpAndSettle();

    await tester.pumpWidget(_host(null));
    await tester.pump(half);
    expect(_height(tester), lessThan(40));
  });

  testWidgets('reduced motion changes instantly', (tester) async {
    await tester.pumpWidget(_host(null, disableAnimations: true));
    await tester.pumpWidget(_host(_box, disableAnimations: true));
    await tester.pump();
    expect(_height(tester), 80);
    await tester.pumpWidget(_host(null, disableAnimations: true));
    await tester.pump();
    expect(_height(tester), 0);
  });

  testWidgets('the same child keeps its state across updates', (tester) async {
    await tester.pumpWidget(_host(const _Counter()));
    final state = tester.state(find.byType(_Counter));
    await tester.pumpWidget(_host(const _Counter()));
    expect(tester.state(find.byType(_Counter)), same(state));
  });
}

class _Counter extends StatefulWidget {
  const _Counter();

  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> {
  @override
  Widget build(BuildContext context) => const SizedBox(height: 20, width: 20);
}
