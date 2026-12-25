import 'package:flutter_test/flutter_test.dart';
import 'package:movies_app/core/design_system/foundations/app_colors.dart';

import '../support/fakes.dart';

void main() {
  setUpAll(loadFonts);

  testWidgets('app starts straight into home when onboarded', (tester) async {
    useSurface(tester);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    expect(find.text('Discover'), findsOneWidget);
    expect(find.text('Library'), findsOneWidget);
    expect(AppColors.textSecondary, isNotNull);
  });
}
