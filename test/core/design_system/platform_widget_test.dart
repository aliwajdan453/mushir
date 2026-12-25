import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:movies_app/core/design_system/foundations/platform_widget.dart';

class _Probe extends PlatformWidget {
  const _Probe();

  @override
  Widget buildCupertino(BuildContext context) => const Text('cupertino');

  @override
  Widget buildMaterial(BuildContext context) => const Text('material');
}

void main() {
  testWidgets(
    'picks the layout for the theme platform',
    (tester) async {
      final platform = defaultTargetPlatform;
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(platform: platform),
          home: const _Probe(),
        ),
      );
      final ios = platform == TargetPlatform.iOS;
      expect(find.text('cupertino'), ios ? findsOneWidget : findsNothing);
      expect(find.text('material'), ios ? findsNothing : findsOneWidget);
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.iOS,
      TargetPlatform.android,
    }),
  );
}
