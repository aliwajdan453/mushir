import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:movies_app/core/design_system/components/app_spinner.dart';
import 'package:movies_app/core/design_system/components/app_text_button.dart';
import 'package:movies_app/core/design_system/components/empty_state.dart';
import 'package:movies_app/core/design_system/components/filter_chip_button.dart';
import 'package:movies_app/core/design_system/components/primary_button.dart';
import 'package:movies_app/core/design_system/components/search_field.dart';
import 'package:movies_app/core/design_system/components/segmented_tabs.dart';
import 'package:movies_app/core/design_system/components/star_rating.dart';
import 'package:movies_app/core/design_system/foundations/app_icons.dart';
import 'package:movies_app/core/design_system/foundations/app_theme.dart';

const _variant = TargetPlatformVariant({
  TargetPlatform.iOS,
  TargetPlatform.android,
});

bool get _ios => defaultTargetPlatform == TargetPlatform.iOS;

Future<void> _pump(WidgetTester tester, Widget child, {double scale = 1}) {
  return tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(),
      builder: (context, app) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(scale)),
        child: app!,
      ),
      home: Scaffold(
        body: Center(child: SizedBox(width: 360, child: child)),
      ),
    ),
  );
}

void main() {
  testWidgets('PrimaryButton', (tester) async {
    var taps = 0;
    await _pump(tester, PrimaryButton(label: 'Go', onPressed: () => taps++));
    expect(find.byType(CupertinoButton), _ios ? findsOneWidget : findsNothing);
    expect(find.byType(FilledButton), _ios ? findsNothing : findsOneWidget);
    await tester.tap(find.text('Go'));
    expect(taps, 1);

    await _pump(tester, const PrimaryButton(label: 'Go', onPressed: null));
    await tester.tap(find.text('Go'));
    expect(taps, 1);

    await _pump(
      tester,
      PrimaryButton(
        label: 'A long label',
        icon: AppIcons.check,
        onPressed: () {},
      ),
      scale: 2,
    );
    expect(tester.takeException(), isNull);
  }, variant: _variant);

  testWidgets('AppTextButton', (tester) async {
    var taps = 0;
    await _pump(tester, AppTextButton(label: 'Retry', onPressed: () => taps++));
    expect(find.byType(CupertinoButton), _ios ? findsOneWidget : findsNothing);
    expect(find.byType(TextButton), _ios ? findsNothing : findsOneWidget);
    await tester.tap(find.text('Retry'));
    expect(taps, 1);

    await _pump(tester, const AppTextButton(label: 'Retry', onPressed: null));
    await tester.tap(find.text('Retry'));
    expect(taps, 1);

    await _pump(
      tester,
      AppTextButton(label: 'Retry', onPressed: () {}),
      scale: 2,
    );
    expect(tester.takeException(), isNull);
  }, variant: _variant);

  testWidgets('SearchField', (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    final changes = <String>[];
    await _pump(
      tester,
      SearchField(controller: controller, onChanged: changes.add, hint: 'Find'),
    );
    expect(
      find.byType(CupertinoSearchTextField),
      _ios ? findsOneWidget : findsNothing,
    );
    await tester.enterText(find.byType(EditableText), 'dune');
    await tester.pump();
    expect(changes.last, 'dune');

    final clear = _ios
        ? find.byIcon(AppIcons.clear.cupertino)
        : find.byTooltip('Clear search');
    await tester.tap(clear);
    await tester.pump();
    expect(controller.text, isEmpty);
    expect(changes.last, '');
    expect(changes, ['dune', '']);

    await _pump(
      tester,
      SearchField(controller: controller, onChanged: (_) {}, hint: 'Find'),
      scale: 2,
    );
    expect(tester.takeException(), isNull);
  }, variant: _variant);

  testWidgets('SegmentedTabs', (tester) async {
    final changes = <int>[];
    Widget tabs(int selected) => SegmentedTabs<int>(
      options: const [SegmentOption(1, 'Movies'), SegmentOption(2, 'Shows')],
      selected: selected,
      onChanged: changes.add,
    );
    await _pump(tester, tabs(1));
    expect(
      find.byType(CupertinoSlidingSegmentedControl<int>),
      _ios ? findsOneWidget : findsNothing,
    );
    expect(
      find.byType(SegmentedButton<int>),
      _ios ? findsNothing : findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('segment-Movies')));
    await tester.pump();
    expect(changes, isEmpty);
    await tester.tap(find.byKey(const ValueKey('segment-Shows')));
    await tester.pump();
    expect(changes, [2]);

    await _pump(tester, tabs(1), scale: 2);
    expect(tester.takeException(), isNull);
  }, variant: _variant);

  testWidgets('FilterPill', (tester) async {
    var taps = 0;
    await _pump(
      tester,
      FilterPill(label: 'Drama', selected: false, onTap: () => taps++),
    );
    expect(find.byType(FilterChip), _ios ? findsNothing : findsOneWidget);
    await tester.tap(find.text('Drama'));
    expect(taps, 1);

    await _pump(
      tester,
      FilterPill(label: 'Drama', selected: true, onTap: () {}),
      scale: 2,
    );
    expect(tester.takeException(), isNull);
  }, variant: _variant);

  testWidgets('StarRating', (tester) async {
    final values = <int?>[];
    await _pump(tester, StarRating(rating: 3, onChanged: values.add));
    await tester.tap(find.byKey(const ValueKey('star-4')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('star-3')));
    await tester.pumpAndSettle();
    expect(values, [4, null]);
    expect(
      find.byIcon(AppIcons.star.cupertino),
      _ios ? findsNWidgets(3) : findsNothing,
    );

    await _pump(tester, StarRating(rating: 3, onChanged: (_) {}), scale: 2);
    expect(tester.takeException(), isNull);
  }, variant: _variant);

  testWidgets('EmptyState', (tester) async {
    var taps = 0;
    await _pump(
      tester,
      EmptyState(
        icon: AppIcons.noResults,
        title: 'No results',
        message: 'Try another title.',
        actionLabel: 'Clear',
        onAction: () => taps++,
      ),
    );
    expect(find.byType(AppTextButton), findsOneWidget);
    await tester.tap(find.text('Clear'));
    expect(taps, 1);

    await _pump(
      tester,
      EmptyState(
        icon: AppIcons.noResults,
        title: 'No results',
        message: 'Try another title.',
        actionLabel: 'Clear',
        onAction: () {},
      ),
      scale: 2,
    );
    expect(tester.takeException(), isNull);
  }, variant: _variant);

  testWidgets('AppSpinner', (tester) async {
    await _pump(tester, const AppSpinner());
    expect(
      find.byType(CupertinoActivityIndicator),
      _ios ? findsOneWidget : findsNothing,
    );
    expect(find.byType(LoadingIndicator), _ios ? findsNothing : findsOneWidget);
  }, variant: _variant);
}
