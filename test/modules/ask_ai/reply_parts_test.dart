import 'package:flutter_test/flutter_test.dart';
import 'package:movies_app/modules/ask_ai/models/reply_parts.dart';

void main() {
  void expectTitle(String line, String title, int? year, String reason) {
    final parsed = parseTitleLine(line);
    expect(parsed, isNotNull, reason: line);
    expect(parsed!.title, title, reason: line);
    expect(parsed.year, year, reason: line);
    expect(parsed.reason, reason, reason: line);
  }

  test('real model lines are read', () {
    expectTitle(
      "- *The Odyssey* [2026] – I would like it because it's a fantastic "
          'adventure.',
      'The Odyssey',
      2026,
      "I would like it because it's a fantastic adventure.",
    );
    expectTitle(
      '- **Heat** (1995): cold and precise',
      'Heat',
      1995,
      'cold and precise',
    );
    expectTitle(
      '- Proxies [2026] - A must-see for fans.',
      'Proxies',
      2026,
      'A must-see for fans.',
    );
    expectTitle(
      '- [Conversations with a Killer]: 2022 – reason',
      'Conversations with a Killer',
      2022,
      'reason',
    );
    expectTitle('1. "Dune: Part Two" (2024)', 'Dune: Part Two', 2024, '');
    expectTitle('2) _Alien_ (1979) - dread', 'Alien', 1979, 'dread');
    expectTitle(
      '- **The Matrix (1999)** - reason',
      'The Matrix',
      1999,
      'reason',
    );
    expectTitle('• **Heat**, 1995 — tense', 'Heat', 1995, 'tense');
  });

  test('a wrapped title without a year is a list candidate', () {
    expectTitle('- **Heat**: cold', 'Heat', null, 'cold');
    expectTitle('1. "Heat"', 'Heat', null, '');
  });

  test('odd bold and numbered shapes still give the title', () {
    expectTitle('1. **"Shin Godzilla"** - text', 'Shin Godzilla', null, 'text');
    expectTitle('**1. *The Mask*** - text', 'The Mask', null, 'text');
    expectTitle('1. ****MobLand** (2025) - text', 'MobLand', 2025, 'text');
    expectTitle('- **Emma** – text', 'Emma', null, 'text');
    expectTitle('**Emma** - text', 'Emma', null, 'text');
    expectTitle(
      '**The Lost Boys** (1987) - Vampires. (Horror, 97 min)',
      'The Lost Boys',
      1987,
      'Vampires. (Horror, 97 min)',
    );
  });

  test('prose and other lines are never titles', () {
    for (final line in [
      'Here are some picks for you:',
      'Heat (1995) is a great film.',
      '- Heat is a great film',
      '- released in 1995 it was great',
      '**Top picks**',
      '**Note**: watch it twice',
      'I loved **Heat** (1995) - great',
      '- [a link](https://x.test) and more',
      '- lower case (1999) - x',
      '',
      '---',
    ]) {
      expect(parseTitleLine(line), isNull, reason: line);
    }
  });

  test('a line sets its marker flag', () {
    expect(parseTitleLine('- **Heat** (1995)')!.hasMarker, isTrue);
    expect(parseTitleLine('**Heat** (1995) - x')!.hasMarker, isFalse);
  });

  test('the key ignores case and wrapping', () {
    expect(
      parseTitleLine('- **The Heat** (1995)')!.key,
      parseTitleLine('- "heat" [1995]')!.key,
    );
  });

  test('a reply splits in order and keeps text between titles', () {
    final parts = splitReply(
      'Sure thing:\n\n- **Heat** (1995) - cold\n- **Alien** (1979)\nEnjoy!',
    );
    expect(parts.map((p) => p.runtimeType), [
      ReplyText,
      ReplyEntry,
      ReplyEntry,
      ReplyText,
    ]);
    expect((parts.first as ReplyText).text, 'Sure thing:\n');
    expect((parts.last as ReplyText).text, 'Enjoy!');
  });

  test('an unfinished last line stays text until complete', () {
    const text = '- **Heat** (1995) - cold\n- **Alien** (1979) - dre';
    final live = splitReply(text, complete: false);
    expect(live.map((p) => p.runtimeType), [ReplyEntry, ReplyText]);
    expect(
      splitReply('$text\n', complete: false),
      everyElement(isA<ReplyEntry>()),
    );
    expect(splitReply('- **Heat** (1995)').single, isA<ReplyEntry>());
    expect(
      splitReply('- **Heat** (1995)', complete: false).single,
      isA<ReplyText>(),
    );
  });

  test('titles inside a code fence stay text', () {
    final parts = splitReply('```\n- **Heat** (1995)\n```');
    expect(parts.single, isA<ReplyText>());
  });

  test('a suggestion reply is kept as one sentence of titles', () {
    expect(
      suggestionSummary(
        'Sure:\n- **Stranger Things** (2016) - eerie\n'
        '- **Dexter** (2006) - dark\n- **True Detective** (2014) - grim\nEnjoy',
      ),
      'I suggested Stranger Things (2016), Dexter (2006) and True Detective '
      '(2014).',
    );
    expect(
      suggestionSummary('- **Heat** (1995) - x'),
      'I suggested Heat (1995).',
    );
    expect(
      suggestionSummary('- **Heat**: x\n- **Alien** (1979)'),
      'I suggested Heat and Alien (1979).',
    );
    expect(suggestionSummary('No list here.'), 'No list here.');
    expect(suggestionSummary('Fine. <tool_code>search_catalog: {}'), 'Fine.');
    expect(withoutToolText('<tool_call>{}'), '');
  });
}
