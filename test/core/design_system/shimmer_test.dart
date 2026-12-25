import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:movies_app/core/design_system/components/shimmer.dart';
import 'package:movies_app/core/design_system/foundations/app_colors.dart';
import 'package:movies_app/core/design_system/foundations/app_motion.dart';

Widget _host({bool reduce = false}) => MediaQuery(
  data: MediaQueryData(disableAnimations: reduce),
  child: const Directionality(
    textDirection: TextDirection.ltr,
    child: SizedBox(width: 100, height: 150, child: Shimmer()),
  ),
);

void main() {
  test('period is 1200 ms', () {
    expect(AppMotion.shimmer, const Duration(milliseconds: 1200));
  });

  testWidgets('sweep repaints without rebuilding', (tester) async {
    await tester.pumpWidget(_host());
    final paint = find.descendant(
      of: find.byType(Shimmer),
      matching: find.byType(CustomPaint),
    );
    final before = tester.widget<CustomPaint>(paint);
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.widget<CustomPaint>(paint), same(before));
    expect(tester.hasRunningAnimations, isTrue);
    expect(find.byType(Shimmer), paints..rect());
  });

  testWidgets('pauses when its ticker mode is off', (tester) async {
    await tester.pumpWidget(TickerMode(enabled: false, child: _host()));
    expect(tester.binding.transientCallbackCount, 0);
  });

  testWidgets('reduced motion is a still fill with no ticker', (tester) async {
    await tester.pumpWidget(_host(reduce: true));
    expect(tester.binding.transientCallbackCount, 0);
    expect(find.byType(CustomPaint), findsNothing);
    final box = tester.widget<ColoredBox>(find.byType(ColoredBox));
    expect(box.color, AppColors.fill);
  });

  testWidgets('disposes without leaking a ticker', (tester) async {
    await tester.pumpWidget(_host());
    await tester.pumpWidget(const SizedBox());
    expect(tester.binding.transientCallbackCount, 0);
  });
}
