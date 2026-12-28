import 'package:flutter_test/flutter_test.dart';
import 'package:movies_app/modules/ask_ai/models/ai_action.dart';
import 'package:movies_app/modules/ask_ai/models/ask_ai_prompt.dart';
import 'package:movies_app/modules/ask_ai/models/ask_filters.dart';
import 'package:movies_app/modules/ask_ai/models/candidate_match.dart';
import 'package:movies_app/modules/ask_ai/models/reply_parts.dart';
import 'package:movies_app/modules/ask_ai/models/search_args.dart';
import 'package:movies_app/modules/ask_ai/models/search_merge.dart';
import 'package:movies_app/modules/ask_ai/models/search_result.dart';
import 'package:movies_app/modules/ask_ai/models/title_ref.dart';

final _now = DateTime(2026, 6);

MergedSearch _merge(
  String request,
  Map<String, Object?> model, {
  String? said,
  AskFilters? previous,
}) => mergeSearch(
  model: cleanSearchArgs(model, now: _now),
  request: request,
  said: said ?? request,
  turnKind: AskKind.any,
  previous: previous,
  now: _now,
);

void main() {
  test('"3 movies with Tom Hanks": the person is added by the app', () {
    final m = _merge('3 movies with Tom Hanks', {
      'kind': 'movie',
      'genres': <String>[],
    });
    expect(m.filters.person, 'Tom Hanks');
    expect(m.kind, 'movie');
    expect(m.count, 3);
    expect(m.note, 'Model searched without filters');
    expect(m.byApp, isTrue);
    expect(m.args['person'], 'Tom Hanks');
    expect(m.modelArgs!.containsKey('person'), isFalse);
    final some = _merge('3 drama movies with Tom Hanks', {
      'genres': ['drama'],
    });
    expect(some.note, 'App added: Tom Hanks');
    expect(some.byApp, isFalse);
  });

  test('"movies like the godfather": the like title wins, genres go', () {
    final m = _merge('movies like the godfather', {
      'genres': ['comedy'],
    });
    expect(m.filters.like, 'the godfather');
    expect(m.filters.genres, isEmpty);
    expect(m.note, contains('like the godfather'));
  });

  test('"romantic comedies from the 90s": the rules read the years', () {
    final m = _merge('romantic comedies from the 90s', {
      'genres': ['romance'],
      'year_from': 1990,
      'year_to': 1990,
    });
    expect(m.filters.yearFrom, 1990);
    expect(m.filters.yearTo, 1999);
    expect(m.filters.genres, containsAll(['comedy', 'romance']));
    expect(m.note, startsWith('App'));
    expect(m.byApp, isFalse);
  });

  test('what the model invents is dropped unless the user said it', () {
    final m = _merge('3 movies with Tom Hanks', {
      'similar_to': 'Tom Hanks Movies',
      'language': 'chinese',
      'person': 'Tom Hanks Movies',
    });
    expect(m.filters.like, isNull);
    expect(m.filters.language, isNull);
    expect(m.filters.person, 'Tom Hanks');
    final said = _merge('something chill', {
      'similar_to': 'Up',
      'language': 'korean',
    }, said: 'I loved Up and korean films\nsomething chill');
    expect(said.filters.like, 'Up');
    expect(said.filters.language, 'ko');
  });

  test('the model may infer a person that is not its like title', () {
    final m = _merge('movies with the guy from Forrest Gump', {
      'person': 'Tom Hanks',
    });
    expect(m.filters.person, 'Tom Hanks');
    final same = _merge('something fun', {
      'person': 'Heat',
      'similar_to': 'Heat',
    }, said: 'Heat\nsomething fun');
    expect(same.filters.person, isNull);
    expect(same.filters.like, 'Heat');
  });

  test('excluded genres are joined, and a wanted genre is never excluded', () {
    final m = _merge('scary movies, no comedy', {
      'exclude_genres': ['horror', 'drama'],
    });
    expect(m.filters.genres, ['horror']);
    expect(m.filters.excluded, unorderedEquals(['comedy', 'drama']));
  });

  test('a model with no filters but a request with some is marked', () {
    final m = _merge('Suggest 3 scary Korean movies from 2010', {});
    expect(m.byApp, isTrue);
    expect(m.note, 'Model searched without filters');
    expect(m.filters.language, 'ko');
    expect(_merge('Suggest a movie', {}).byApp, isFalse);
  });

  test('model arguments are kept only when they differ', () {
    final same = _merge('Suggest 3 scary movies', {
      'kind': 'movie',
      'genres': ['horror'],
      'count': 3,
    });
    expect(same.modelArgs, isNull);
    expect(same.note, isNull);
    final action = AiAction(
      type: AiAction.searchType,
      args: {
        ..._merge('3 movies with Tom Hanks', {}).args,
        'model': const {'kind': 'movie'},
      },
      outcome: AiActionOutcome.done,
    );
    expect(action.label, 'Searched: movie, Tom Hanks');
  });

  test('the label tells a fallback from a model that sent no filters', () {
    const search = AiAction(
      type: AiAction.searchType,
      args: {'kind': 'movie', 'person': 'Tom Hanks'},
      outcome: AiActionOutcome.done,
      byApp: true,
      note: AiAction.noFiltersNote,
    );
    expect(search.label, 'Searched: movie, Tom Hanks');
    expect(
      search.copyWith(note: AiAction.fallbackNote).label,
      'Model did not search, app searched instead: movie, Tom Hanks',
    );
  });

  test('a follow-up adds a new genre to the earlier one', () {
    final first = _merge('scary movies', {});
    final m = _merge('Another one, but funnier', {
      'genres': ['horror'],
    }, previous: first.filters);
    expect(m.filters.genres, ['horror', 'comedy']);
  });

  test('comparative genre words are read', () {
    expect(parseAskFilters('another one but funnier').genres, ['comedy']);
    expect(parseAskFilters('something scarier').genres, ['horror']);
    expect(parseAskFilters('the saddest ones').genres, ['drama']);
  });

  test('a title is matched by name when the model wrote another year', () {
    const entity = TitleRef(
      id: 1,
      type: 'movie',
      title: 'The Entity',
      year: 1982,
    );
    const other = TitleRef(id: 2, type: 'movie', title: 'Heat', year: 1995);
    ReplyTitle written(String t, [int? y]) =>
        ReplyTitle(title: t, year: y, reason: '');
    expect(
      mapSuggestedTitle(written('The Entity', 2022), [entity, other]),
      entity,
    );
    expect(
      mapSuggestedTitle(written('The Entity (2022)'), [entity, other]),
      entity,
    );
    expect(
      mapSuggestedTitle(written('Unknown', 2022), [entity, other]),
      isNull,
    );
    const twin = TitleRef(id: 3, type: 'tv', title: 'The Entity', year: 2020);
    expect(
      mapSuggestedTitle(written('The Entity (2022)'), [entity, twin]),
      isNull,
    );
  });

  test('reply lines in all the shapes seen are titles', () {
    for (final line in [
      '- **Heat** (1995) - reason',
      '- - **Heat** (1995) - reason',
      '**Heat (1995)** - reason',
      '**Heat** (1995) - reason',
    ]) {
      final t = parseTitleLine(line);
      expect(t?.title, 'Heat', reason: line);
      expect(t?.year, 1995, reason: line);
      expect(t?.reason, 'reason', reason: line);
    }
  });

  test('a fallback message keeps to the size limit', () {
    final lines = [for (var i = 0; i < 30; i++) '${'x' * 400} $i'];
    final text = buildAskAiMessage(
      'Suggest 3 movies',
      kind: 'movie',
      suggestion: true,
      found: SearchResult(lines: lines, pick: 3, answerFormat: ''),
    );
    expect(text.length, lessThanOrEqualTo(6000));
    expect(text, contains(askAiPickLine(3)));
  });
}
