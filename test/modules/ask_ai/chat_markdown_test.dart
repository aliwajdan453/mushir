import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:movies_app/core/design_system/foundations/app_theme.dart';
import 'package:movies_app/modules/ask_ai/models/markdown_text.dart';
import 'package:movies_app/modules/ask_ai/widgets/chat_markdown.dart';

const _variant = TargetPlatformVariant({
  TargetPlatform.iOS,
  TargetPlatform.android,
});

Future<void> _pump(
  WidgetTester tester,
  String text, {
  bool streaming = false,
  double scale = 1,
  double width = 360,
}) {
  return tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(),
      builder: (context, app) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(scale)),
        child: app!,
      ),
      home: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: width,
            child: SingleChildScrollView(
              child: ChatMarkdown(text: text, streaming: streaming),
            ),
          ),
        ),
      ),
    ),
  );
}

String _shown(WidgetTester tester) {
  final b = StringBuffer();
  for (final r in tester.widgetList<RichText>(find.byType(RichText))) {
    b.write(r.text.toPlainText(includeSemanticsLabels: false));
    b.write('\n');
  }
  return b.toString();
}

const _doc = '''
# Title

Some **bold**, *italic* and `code` here.

- *The Odyssey* [2026] – I would like it because it's a fantastic adventure.
- **Heat** (1995): cold and precise

1. First
2. Second

> A quote

```dart
final aVeryLongLineOfCode = someFunction(argumentNumberOne, argumentNumberTwo);
```

| Name | Year | Notes |
| --- | --- | --- |
| Heat | 1995 | A long note that goes on and on and on |
''';

class _NoHttp extends HttpOverrides {
  int requests = 0;
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    requests++;
    return super.createHttpClient(context);
  }
}

void main() {
  group('markdownToPlainText', () {
    test('strips marks from the first non-empty line', () {
      expect(
        markdownToPlainText('\n\n- **Heat** (1995): cold'),
        'Heat (1995): cold',
      );
      expect(markdownToPlainText('## A *fine* `pick`'), 'A fine pick');
      expect(markdownToPlainText('1. [Link](http://x.y) now'), 'Link now');
      expect(markdownToPlainText('![alt](http://x.y/a.png) hi'), 'alt hi');
      expect(
        markdownToPlainText('- *The Odyssey* [2026] – ok'),
        'The Odyssey [2026] – ok',
      );
      expect(
        markdownToPlainText('> quoted __bold__ ~~gone~~'),
        'quoted bold gone',
      );
    });

    test('keeps real asterisks, underscores and dashes', () {
      expect(
        markdownToPlainText('Spider-Man: Far From Home'),
        'Spider-Man: Far From Home',
      );
      expect(
        markdownToPlainText('use snake_case and my_var_name'),
        'use snake_case and my_var_name',
      );
      expect(markdownToPlainText('2 * 3 = 6 and a*b'), '2 * 3 = 6 and a*b');
      expect(markdownToPlainText(''), '');
      expect(markdownToPlainText('   \n\n'), '');
    });
  });

  group('markdownForStreaming', () {
    test('holds back half-written marks', () {
      expect(markdownForStreaming('Hello **bol'), 'Hello');
      expect(
        markdownForStreaming('- *The Odyssey* a\n- *Tit'),
        '- *The Odyssey* a',
      );
      expect(markdownForStreaming('- **Heat** x\n-'), '- **Heat** x');
      expect(markdownForStreaming('Text `co'), 'Text');
      expect(markdownForStreaming('See [the doc](http://x'), 'See');
      expect(markdownForStreaming('![alt](http'), '');
      expect(markdownForStreaming('Hi ~~st'), 'Hi');
    });

    test('leaves finished or plain text alone', () {
      expect(
        markdownForStreaming('A **b** and *c* [2026]'),
        'A **b** and *c* [2026]',
      );
      expect(
        markdownForStreaming('2 * 3 and snake_case'),
        '2 * 3 and snake_case',
      );
      expect(markdownForStreaming('Spider-Man'), 'Spider-Man');
    });

    test('closes an open fence and holds a partial one', () {
      expect(markdownForStreaming('```dart\nvar a'), '```dart\nvar a\n```');
      expect(
        markdownForStreaming('```dart\nvar a\n``'),
        '```dart\nvar a\n\n```'.replaceAll('\n\n', '\n'),
      );
      expect(
        markdownForStreaming('```dart\nvar a\n```'),
        '```dart\nvar a\n```',
      );
    });

    test('holds back an unfinished table', () {
      expect(markdownForStreaming('Intro\n\n| A | B'), 'Intro');
      expect(markdownForStreaming('Intro\n\n| A | B |'), 'Intro');
      expect(
        markdownForStreaming('| A | B |\n| --- | --- |\n| 1 |'),
        '| A | B |\n| --- | --- |',
      );
      expect(
        markdownForStreaming('| A | B |\n| --- | --- |\n| 1 | 2 |'),
        '| A | B |\n| --- | --- |\n| 1 | 2 |',
      );
    });
  });

  group('markdownWithoutImages', () {
    test('swaps images for alt text but not inside code', () {
      expect(markdownWithoutImages('a ![cat](http://x/c.png) b'), 'a cat b');
      expect(markdownWithoutImages('`![a](b)`'), '`![a](b)`');
      expect(markdownWithoutImages('```\n![a](b)\n```'), '```\n![a](b)\n```');
    });
  });

  group('ChatMarkdown', () {
    testWidgets('renders every block without raw marks', (tester) async {
      await _pump(tester, _doc);
      expect(tester.takeException(), isNull);
      final shown = _shown(tester);
      expect(shown, isNot(contains('**')));
      expect(shown, contains('The Odyssey'));
      expect(shown, contains('[2026]'));
      expect(shown, contains('Heat'));
      expect(shown, contains('(1995): cold and precise'));
      expect(shown, contains('Title'));
      expect(shown, contains('A quote'));
      expect(shown, contains('aVeryLongLineOfCode'));
      expect(shown, contains('Notes'));
      expect(shown, isNot(contains('## ')));
      expect(shown, isNot(contains('| ---')));
    }, variant: _variant);

    testWidgets('headings are at most headline size', (tester) async {
      await _pump(tester, '# One\n\n## Two\n\n### Three');
      for (final word in ['One', 'Two', 'Three']) {
        final rich = tester
            .widgetList<RichText>(find.byType(RichText))
            .firstWhere((r) => r.text.toPlainText().contains(word));
        expect(rich.text.style?.fontSize ?? 99, lessThanOrEqualTo(17));
      }
    }, variant: _variant);

    testWidgets('wide code and tables never overflow at scale 2 and 300pt', (
      tester,
    ) async {
      await _pump(tester, _doc, scale: 2, width: 300);
      expect(tester.takeException(), isNull);
      expect(find.byType(SingleChildScrollView), findsWidgets);
    }, variant: _variant);

    testWidgets('links, html and dollars stay inert text', (tester) async {
      await _pump(
        tester,
        'Costs \$5 and \$10 total. [click](http://evil.example) <b>x</b> '
        'http://evil.example \\(a+b\\)',
      );
      expect(tester.takeException(), isNull);
      final shown = _shown(tester);
      expect(shown, contains('\$5 and \$10'));
      expect(shown, contains('click'));
      expect(shown, isNot(contains('http://evil.example)')));
    }, variant: _variant);

    testWidgets('images are never fetched', (tester) async {
      final overrides = _NoHttp();
      await HttpOverrides.runZoned(
        () async {
          await _pump(
            tester,
            'Poster ![A cat](http://example.invalid/c.png) end',
          );
          await tester.pump(const Duration(seconds: 1));
          expect(_shown(tester), contains('A cat'));
          expect(tester.takeException(), isNull);
        },
        createHttpClient: (c) {
          overrides.requests++;
          throw StateError('network used');
        },
      );
      expect(overrides.requests, 0);
    }, variant: _variant);

    testWidgets('text can be selected', (tester) async {
      await _pump(tester, 'Select me please');
      expect(find.byType(SelectionArea), findsOneWidget);
    }, variant: _variant);

    testWidgets('same text does not re-parse', (tester) async {
      Widget markdown() => tester.widget(
        find.byWidgetPredicate(
          (w) => w.runtimeType.toString() == 'GptMarkdown',
        ),
      );
      await _pump(tester, 'Same **text**');
      final first = markdown();
      await _pump(tester, 'Same **text**');
      expect(identical(markdown(), first), isTrue);
      await _pump(tester, 'Other **text**');
      expect(identical(markdown(), first), isFalse);
    });

    testWidgets('streams a long reply character by character', (tester) async {
      final reply = List.generate(
        4,
        (i) => '$_doc\n\nParagraph $i with **bold $i** and *it* `c`.\n',
      ).join('\n');
      for (var n = 0; n <= reply.length; n++) {
        await _pump(tester, reply.substring(0, n), streaming: true);
        expect(tester.takeException(), isNull, reason: 'at $n');
        expect(_shown(tester), isNot(contains('**')), reason: 'at $n');
      }
      await _pump(tester, reply);
      expect(tester.takeException(), isNull);
    });
  });
}
