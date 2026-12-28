import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:movies_app/modules/ask_ai/models/chat_message.dart';
import 'package:movies_app/modules/ask_ai/view_models/ask_ai_live.dart';
import 'package:movies_app/modules/ask_ai/widgets/chat_message_list.dart';

import '../../support/fakes.dart';

const _platforms = TargetPlatformVariant({
  TargetPlatform.iOS,
  TargetPlatform.android,
});

final _jump = find.byKey(const ValueKey('chat-jump'));

String _paragraphs(int n) => List.filled(
  n,
  'A long line of plain reply text for the chat.',
).join('\n\n');

List<ChatMessage> _chat() => [
  for (var i = 0; i < 6; i++)
    ChatMessage(id: i, fromUser: i.isEven, text: _paragraphs(i.isEven ? 1 : 8)),
];

void main() {
  setUpAll(loadFonts);

  Future<ScrollPosition> open(
    WidgetTester tester, {
    bool replying = false,
  }) async {
    useSurface(tester);
    await tester.pumpWidget(
      testApp(
        home: Scaffold(
          body: ChatMessageList(
            messages: _chat(),
            replying: replying,
            onRetry: () {},
            onNewChat: () {},
          ),
        ),
      ),
    );
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    return tester
        .state<ScrollableState>(
          find
              .descendant(
                of: find.byType(ListView),
                matching: find.byType(Scrollable),
              )
              .first,
        )
        .position;
  }

  // A finger moves a few points per frame; one big drag would hide a jump back.
  Future<TestGesture> slowDrag(WidgetTester tester, double dy) async {
    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(ListView)),
    );
    final steps = (dy.abs() / 4).round();
    for (var i = 0; i < steps; i++) {
      await gesture.moveBy(Offset(0, dy / steps));
      await tester.pump(const Duration(milliseconds: 16));
    }
    return gesture;
  }

  testWidgets('opens at the bottom and a slow drag scrolls up', (tester) async {
    final position = await open(tester);
    expect(position.extentAfter, 0);
    final gesture = await slowDrag(tester, 240);
    await tester.pump(const Duration(milliseconds: 200));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(position.extentAfter, greaterThan(150));
    expect(_jump, findsOneWidget);
    await tester.tap(_jump);
    await tester.pumpAndSettle();
    expect(position.extentAfter, 0);
    expect(_jump, findsNothing);
  }, variant: _platforms);

  testWidgets('a short drag near the bottom stays where it was left', (
    tester,
  ) async {
    final position = await open(tester);
    final gesture = await slowDrag(tester, 44);
    await tester.pump(const Duration(milliseconds: 200));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(position.extentAfter, greaterThan(5));
  }, variant: _platforms);

  testWidgets('a growing reply is followed, but never pulls a drag back', (
    tester,
  ) async {
    final position = await open(tester, replying: true);
    final live = ProviderScope.containerOf(
      tester.element(find.byType(ChatMessageList)),
    ).read(askAiReplyProvider.notifier);
    for (var n = 1; n < 8; n++) {
      live.write(_paragraphs(n));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(position.extentAfter, lessThan(1));

    final gesture = await slowDrag(tester, 40);
    final held = position.pixels;
    live.write(_paragraphs(9));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(position.pixels, closeTo(held, 1));
    await gesture.up();
    await tester.pump();
  }, variant: _platforms);
}
