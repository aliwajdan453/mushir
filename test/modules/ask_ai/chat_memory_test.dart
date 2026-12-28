import 'package:flutter_test/flutter_test.dart';
import 'package:movies_app/modules/ask_ai/models/chat_memory.dart';
import 'package:movies_app/modules/ask_ai/models/text_cut.dart';

void main() {
  void send(
    ChatMemory m,
    String text,
    String reply, {
    bool tool = false,
    String? remember,
  }) => m.finishSend(
    text: text,
    reply: reply,
    usedTool: tool,
    remember: remember,
  );

  test('a plain turn keeps the chat as it is', () {
    final m = ChatMemory();
    send(m, 'hi', 'hello');
    expect(m.takeRebuild(), isNull);
    expect(m.replay.single.user, 'hi');
  });

  test('a tool turn keeps the short form and asks for one rebuild', () {
    final m = ChatMemory();
    send(m, "I can't stand gore", 'Noted.');
    m.finishSend(
      text: 'Suggest 2 movies',
      reply: 'a long reply with lines',
      usedTool: true,
      rememberReply: (_) => 'I suggested A and B.',
    );
    final replay = m.takeRebuild()!;
    expect(replay.map((e) => e.user), [
      "I can't stand gore",
      'Suggest 2 movies',
    ]);
    expect(replay.last.reply, 'I suggested A and B.');
    expect(m.takeRebuild(), isNull);
  });

  test('a send with remember keeps that text and rebuilds', () {
    final m = ChatMemory();
    send(m, 'request\n\nChoose only from: ...', 'ok', remember: 'request');
    expect(m.replay.single.user, 'request');
    expect(m.takeRebuild(), isNotNull);
  });

  test('a tool turn with no reply still rebuilds, and keeps nothing', () {
    final m = ChatMemory();
    send(m, 'x', '', tool: true);
    expect(m.replay, isEmpty);
    expect(m.takeRebuild(), isEmpty);
  });

  test('forgetting drops only a kept exchange and rebuilds', () {
    final m = ChatMemory();
    send(m, 'first', 'one');
    send(m, 'second', 'two');
    m.forgetLast();
    expect(m.replay.map((e) => e.user), ['first']);
    expect(m.takeRebuild(), isNotNull);
    send(m, 'third', '');
    m.forgetLast();
    expect(m.replay.map((e) => e.user), ['first']);
  });

  test('the replay is the last six, long messages cut', () {
    final m = ChatMemory();
    for (var i = 0; i < 9; i++) {
      send(m, 'question $i ${'word ' * 100}', 'answer $i ${'text ' * 200}');
    }
    final replay = m.replay;
    expect(replay, hasLength(ChatMemory.keptExchanges));
    expect(replay.first.user, startsWith('question 3'));
    for (final e in replay) {
      expect(e.user.length, lessThanOrEqualTo(ChatMemory.userChars + 3));
      expect(e.reply.length, lessThanOrEqualTo(ChatMemory.replyChars + 3));
      expect(e.reply, endsWith('...'));
    }
  });

  test('clear forgets everything', () {
    final m = ChatMemory();
    send(m, 'a', 'b', tool: true);
    m.clear();
    expect(m.replay, isEmpty);
    expect(m.takeRebuild(), isNull);
  });

  test('cutAtWord cuts at a word end and keeps short text', () {
    expect(cutAtWord('a short plot', 90), 'a short plot');
    expect(cutAtWord('one two three four', 10), 'one two...');
    expect(cutAtWord('  spaced \n out  ', 90), 'spaced out');
    expect(cutAtWord('abcdefghijklmnop', 5), 'abcde...');
  });
}
