import 'package:flutter_test/flutter_test.dart';
import 'package:movies_app/ui/theme.dart';

import 'ui/support/fakes.dart';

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
