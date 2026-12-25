import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:movies_app/modules/detail/providers/title_detail_providers.dart';
import 'package:movies_app/modules/detail/views/detail_page.dart';
import 'package:movies_app/shared/titles/models/title_view.dart';

import '../../support/fakes.dart';

void main() {
  setUpAll(loadFonts);

  Widget detail({TitleView? title, List<RelatedTitle> related = const []}) =>
      testApp(
        home: const DetailPage(id: 7, type: 'movie', heroTag: 'x'),
        titleById: titleByIdProvider.overrideWith((ref, arg) => title),
        related: relatedTitlesProvider.overrideWith((ref, arg) => related),
      );

  testWidgets('a title with every optional field missing renders', (
    tester,
  ) async {
    useSurface(tester);
    await tester.pumpWidget(detail(title: bareTitle()));
    await tester.pumpAndSettle();
    expect(find.text('Bare'), findsWidgets);
    expect(find.text('More like this'), findsNothing);
    expect(find.textContaining('votes'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('unknown title shows not found', (tester) async {
    useSurface(tester);
    await tester.pumpWidget(detail());
    await tester.pumpAndSettle();
    expect(find.text('Title not found'), findsOneWidget);
  });

  testWidgets('full title with related rail at text scale 2.0', (tester) async {
    useSurface(tester, textScale: 2);
    final full =
        fakeTitle(
          7,
          name: 'A Fairly Long Title That Wraps Over Several Lines',
          overview: List.filled(
            40,
            'A long sentence about the plot.',
          ).join(' '),
        ).copyWith(
          originalTitle: 'Un titre original très long',
          tagline: 'A tagline',
          runtime: 134,
          cast: ['One', 'Two', 'Three'],
          directors: ['Someone'],
          countries: ['United States of America'],
          status: 'Released',
        );
    await tester.pumpWidget(
      detail(
        title: full,
        related: [
          const RelatedTitle(
            id: 1,
            type: 'movie',
            title: 'In library',
            inCatalog: true,
            watched: true,
          ),
          const RelatedTitle(id: 2, type: 'movie', title: 'Outside'),
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Un titre original très long'), findsOneWidget);
    expect(find.textContaining('2h 14m'), findsOneWidget);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -2000));
    await tester.pumpAndSettle();
    expect(find.text('More like this'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('rating a title calls the marks notifier', (tester) async {
    useSurface(tester);
    final marks = FakeMarks();
    await tester.pumpWidget(
      testApp(
        marks: marks,
        home: const DetailPage(id: 7, type: 'movie', heroTag: 'x'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('star-4')));
    await tester.tap(find.byKey(const ValueKey('star-4')));
    await tester.pump();
    expect(marks.log, contains('rating:movie:7:4'));
  });
}
