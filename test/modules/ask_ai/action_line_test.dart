import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:movies_app/core/design_system/components/pressable.dart';
import 'package:movies_app/core/design_system/foundations/app_theme.dart';
import 'package:movies_app/modules/ask_ai/models/ai_action.dart';
import 'package:movies_app/modules/ask_ai/models/chat_message.dart';
import 'package:movies_app/modules/ask_ai/view_models/ask_ai_live.dart';
import 'package:movies_app/modules/ask_ai/widgets/action_line.dart';
import 'package:movies_app/modules/ask_ai/widgets/ask_ai_reply.dart';
import 'package:movies_app/modules/ask_ai/widgets/message_bubble.dart';
import 'package:movies_app/modules/ask_ai/widgets/thinking_indicator.dart';

import '../../support/fakes.dart';

const _platforms = TargetPlatformVariant({
  TargetPlatform.iOS,
  TargetPlatform.android,
});

AiAction _search({
  Map<String, Object?> args = const {
    'genres': ['horror'],
    'person': 'Tom Hanks',
    'max_minutes': 120,
  },
  AiActionOutcome outcome = AiActionOutcome.done,
  int? count = 28,
  List<String> titles = const ['Big', 'Cast Away'],
  List<String> relaxed = const [],
  bool byApp = false,
  String? note,
  int? durationMs = 1200,
}) => AiAction(
  type: AiAction.searchType,
  args: args,
  outcome: outcome,
  count: count,
  titles: titles,
  relaxed: relaxed,
  byApp: byApp,
  note: note,
  durationMs: durationMs,
);

Widget _app(Widget child, {double scale = 1, bool reduced = false}) =>
    ProviderScope(
      child: MaterialApp(
        theme: buildAppTheme(),
        builder: (context, app) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(scale),
            disableAnimations: reduced,
          ),
          child: app!,
        ),
        home: Scaffold(
          body: SingleChildScrollView(
            child: SizedBox(width: 320, child: child),
          ),
        ),
      ),
    );

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _tap(WidgetTester tester) async {
  await tester.tap(find.byType(Pressable).first);
  await _settle(tester);
}

void main() {
  setUpAll(loadFonts);

  testWidgets('no actions draws nothing', (tester) async {
    await tester.pumpWidget(_app(const ActionLines(actions: [])));
    expect(find.byType(ActionLine), findsNothing);
  });

  testWidgets('collapsed shows one line, expands and collapses', (
    tester,
  ) async {
    await tester.pumpWidget(_app(ActionLines(actions: [_search()])));
    const summary = 'Searched: horror, Tom Hanks, under 2 hours · 28 found';
    expect(find.text(summary), findsOneWidget);
    expect(find.textContaining('Took'), findsNothing);
    expect(find.bySemanticsLabel('$summary, collapsed'), findsOneWidget);
    await _tap(tester);
    expect(find.bySemanticsLabel('$summary, expanded'), findsOneWidget);
    expect(find.textContaining('Took 1.2 s'), findsOneWidget);
    expect(find.textContaining('Genres: horror'), findsOneWidget);
    expect(find.textContaining('Big\nCast Away'), findsOneWidget);
    await _tap(tester);
    expect(find.textContaining('Took'), findsNothing);
  });

  testWidgets('a finished reply shows its action line above the text', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        ChatMessageView(
          message: ChatMessage(
            id: 1,
            fromUser: false,
            text: 'Here is my pick',
            actions: [_search()],
          ),
        ),
      ),
    );
    await _settle(tester);
    final line = tester.getTopLeft(find.byType(ActionLine).first).dy;
    final text = tester.getTopLeft(find.text('Here is my pick')).dy;
    expect(line, lessThan(text));
  });

  testWidgets('touch target is at least 44 high', (tester) async {
    await tester.pumpWidget(_app(ActionLines(actions: [_search()])));
    expect(tester.getSize(find.byType(ActionLine)).height, 44);
  });

  testWidgets('running shows the thinking label, not a chevron', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        ActionLines(
          actions: [
            _search(outcome: AiActionOutcome.running, count: null, titles: []),
          ],
        ),
      ),
    );
    final indicator = tester.widget<ThinkingIndicator>(
      find.byType(ThinkingIndicator),
    );
    expect(indicator.label, 'Searching your library');
    expect(find.byType(Icon), findsNothing);
  });

  testWidgets('failed and empty say so in words', (tester) async {
    await tester.pumpWidget(
      _app(
        ActionLines(
          actions: [
            _search(
              outcome: AiActionOutcome.failed,
              count: null,
              titles: [],
              note: 'Catalog busy',
            ),
            _search(outcome: AiActionOutcome.empty, count: 0, titles: []),
          ],
        ),
      ),
    );
    expect(find.textContaining('· Failed'), findsOneWidget);
    expect(find.textContaining('· None found'), findsOneWidget);
    await tester.tap(find.byType(Pressable).first);
    await _settle(tester);
    expect(find.textContaining('This did not work.'), findsOneWidget);
    expect(find.textContaining('Catalog busy'), findsOneWidget);
    await tester.tap(find.byType(Pressable).last);
    await _settle(tester);
    expect(find.textContaining('Nothing matched.'), findsOneWidget);
  });

  testWidgets('byApp, relaxed and note show', (tester) async {
    await tester.pumpWidget(
      _app(
        ActionLines(
          actions: [
            _search(
              byApp: true,
              relaxed: ['max_minutes', 'year_from'],
              note: 'The app searched for you.',
            ),
          ],
        ),
      ),
    );
    expect(
      find.textContaining('Model did not search, app searched instead'),
      findsOneWidget,
    );
    await _tap(tester);
    expect(find.textContaining('Loosened: max_minutes, year_from'), findsOne);
    expect(find.textContaining('The app searched for you.'), findsOneWidget);
  });

  testWidgets('model args read as what the model asked for', (tester) async {
    await tester.pumpWidget(
      _app(
        ActionLines(
          actions: [
            _search(args: const {'model': 'something funnier'}),
          ],
        ),
      ),
    );
    await _tap(tester);
    expect(
      find.textContaining('The model asked for: something funnier'),
      findsOneWidget,
    );
  });

  testWidgets('lists ten titles then the rest as a count', (tester) async {
    final titles = [for (var i = 1; i <= 14; i++) 'Title $i'];
    await tester.pumpWidget(
      _app(ActionLines(actions: [_search(titles: titles)])),
    );
    await _tap(tester);
    expect(find.textContaining('Title 10'), findsOneWidget);
    expect(find.textContaining('Title 11'), findsNothing);
    expect(find.textContaining('and 4 more'), findsOneWidget);
  });

  test('null and damaged saved actions give no lines', () {
    expect(AiAction.decode(null), isEmpty);
    expect(AiAction.decode('not json'), isEmpty);
    expect(AiAction.decode('{"a":1}'), isEmpty);
    expect(AiAction.decode('[1,"x"]'), isEmpty);
  });

  testWidgets('saved actions round trip into lines', (tester) async {
    final saved = AiAction.encode([_search()]);
    await tester.pumpWidget(_app(ActionLines(actions: AiAction.decode(saved))));
    expect(find.byType(ActionLine), findsOneWidget);
  });

  testWidgets('text scale 2 does not overflow, open or closed', (tester) async {
    await tester.pumpWidget(
      _app(
        ActionLines(
          actions: [_search(note: 'A fairly long note for the line')],
        ),
        scale: 2,
      ),
    );
    await _tap(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('reduced motion opens at once', (tester) async {
    await tester.pumpWidget(
      _app(ActionLines(actions: [_search()]), reduced: true),
    );
    await tester.tap(find.byType(Pressable));
    await tester.pump();
    await tester.pump();
    expect(find.textContaining('Took 1.2 s'), findsOneWidget);
  });

  testWidgets('open state survives a rebuild with new data', (tester) async {
    final actions = ValueNotifier([_search()]);
    await tester.pumpWidget(
      _app(
        ValueListenableBuilder(
          valueListenable: actions,
          builder: (_, list, _) => ActionLines(actions: list),
        ),
      ),
    );
    await _tap(tester);
    actions.value = [_search(durationMs: 2500)];
    await _settle(tester);
    expect(find.textContaining('Took 2.5 s'), findsOneWidget);
  });

  testWidgets('live line hands over to the finished line', (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    container.read(askAiActionsProvider.notifier).write([
      _search(outcome: AiActionOutcome.running, count: null, titles: []),
    ]);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: buildAppTheme(),
          home: const Scaffold(
            body: StreamingReply(kind: 'any', scope: 's', candidates: []),
          ),
        ),
      ),
    );
    await _settle(tester);
    // One indicator only: the action line's.
    expect(find.byType(ThinkingIndicator), findsOneWidget);
    expect(
      tester.widget<ThinkingIndicator>(find.byType(ThinkingIndicator)).label,
      'Searching your library',
    );
    container.read(askAiActionsProvider.notifier).write([_search()]);
    await _settle(tester);
    expect(find.textContaining('28 found'), findsOneWidget);
    expect(find.text('Thinking'), findsOneWidget);
  }, variant: _platforms);
}
