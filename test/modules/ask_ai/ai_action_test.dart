import 'package:flutter_test/flutter_test.dart';
import 'package:movies_app/modules/ask_ai/models/ai_action.dart';

void main() {
  const search = AiAction(
    type: 'search',
    args: {
      'kind': 'movie',
      'genres': ['horror'],
      'person': 'Tom Hanks',
      'max_minutes': 120,
    },
    relaxed: ['year_from'],
    count: 28,
    titles: ['Alien (1979)'],
    outcome: AiActionOutcome.done,
    note: 'n',
    durationMs: 40,
  );

  test('encode and decode round trip', () {
    final json = AiAction.encode([search, const AiAction(type: 'details')]);
    expect(AiAction.decode(json), [search, const AiAction(type: 'details')]);
    expect(AiAction.decode(json).first.hashCode, search.hashCode);
  });

  test('encode of empty is null', () => expect(AiAction.encode([]), isNull));

  test('bad data never throws', () {
    expect(AiAction.decode(null), isEmpty);
    expect(AiAction.decode(''), isEmpty);
    expect(AiAction.decode('{oops'), isEmpty);
    expect(AiAction.decode('{"a":1}'), isEmpty);
    expect(AiAction.decode('[1,"x",null]'), isEmpty);
    final r = AiAction.decode(
      '[5,{"type":"search","args":3,"count":"x","titles":[1,"A"],'
      '"outcome":"zzz","relaxed":"q"},{"type":"future"}]',
    );
    expect(r, hasLength(2));
    expect(r[0].args, isEmpty);
    expect(r[0].count, isNull);
    expect(r[0].titles, ['A']);
    expect(r[0].outcome, AiActionOutcome.failed);
    expect(r[1].type, 'future');
    expect(r[1].label, 'Used a tool: future');
  });

  test('labels', () {
    expect(search.label, 'Searched: movie, horror, Tom Hanks, under 2 hours');
    expect(search.foundLabel, '28 found');
    expect(
      search.copyWith(outcome: AiActionOutcome.running).label,
      'Searching your library',
    );
    expect(
      search.copyWith(byApp: true).label,
      startsWith('Model did not search, app searched instead: movie'),
    );
    expect(
      const AiAction(type: 'details', args: {'title': 'Inception'}).label,
      'Read details: Inception',
    );
    expect(search.copyWith(count: 0).foundLabel, 'None found');
    expect(search.copyWith(count: 1).foundLabel, '1 found');
    const loose = AiAction(
      type: 'search',
      args: {
        'exclude_genres': ['comedy'],
        'year_from': 1990,
        'max_minutes': 90,
      },
      outcome: AiActionOutcome.done,
    );
    expect(loose.label, 'Searched: not comedy, from 1990 on, under 90 minutes');
    expect(
      const AiAction(type: 'search', outcome: AiActionOutcome.done).label,
      'Searched: your library',
    );
    expect(const AiAction(type: 'details').foundLabel, isNull);
  });
}
