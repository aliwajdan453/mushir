import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:movies_app/modules/ask_ai/models/ask_ai_prompt.dart';
import 'package:movies_app/modules/ask_ai/models/search_result.dart';
import 'package:movies_app/modules/ask_ai/models/turn_clock.dart';
import 'package:movies_app/shared/titles/models/title_view.dart';

TitleView _title(
  int id, {
  String type = 'movie',
  String overview = 'A man finds an old map in his late father attic. It leads him somewhere unexpected and very far away from home.',
  bool watchlisted = false,
  int? runtime = 104,
  int? seasons,
  List<String> keywords = const ['heist', 'twist', 'night', 'extra'],
}) => TitleView(
  id: id,
  type: type,
  title: 'Title $id',
  overview: overview,
  genreIds: const [27, 53],
  originalLanguage: 'en',
  year: 2020,
  runtime: runtime,
  seasons: seasons,
  keywords: keywords,
  watchlisted: watchlisted,
);

SearchResult _result(
  List<TitleView> titles, {
  List<TitleView> liked = const [],
}) => buildSearchResult(
  titles: titles,
  pick: 3,
  answerFormat: 'Pick 3.',
  liked: liked,
);

void main() {
  test('a title line is ready to copy as a reply line', () {
    final line = titleLine(_title(1, watchlisted: true), because: 'Heat');
    expect(
      line,
      '**Title 1** (2020) - A man finds an old map in his late father attic. '
      'It leads him somewhere unexpected and very far away from home. '
      'Because you watched Heat. On your watchlist. '
      '(Horror, Thriller, 104 min)',
    );
    expect(line, isNot(contains('|')));
    expect(line, isNot(contains('Themes')));
  });

  test('a show shows its seasons, and missing parts are skipped', () {
    expect(
      titleLine(_title(2, type: 'tv', seasons: 3, overview: '')),
      '**Title 2** (2020) - (Horror, Thriller, 3 seasons)',
    );
    expect(
      titleLine(_title(4, runtime: null, overview: 'Short plot')),
      '**Title 4** (2020) - Short plot. (Horror, Thriller)',
    );
  });

  test('the plot is cut at a sentence end near 140, else at a word end', () {
    final sentences = '${'First sentence here. ' * 3}${'x' * 150}';
    expect(
      titleLine(_title(1, overview: sentences)),
      contains(
        ' - First sentence here. First sentence here. First sentence '
        'here. (Horror',
      ),
    );
    final long = 'word ' * 60;
    expect(titleLine(_title(1, overview: long)), contains('word...'));
  });

  test('the answer format names how many titles, with no example', () {
    expect(
      askAiPickLine(3),
      'Answer with the 3 titles from this list that fit the user best, one '
      'per line, each shortened to one sentence.',
    );
    expect(
      askAiPickLine(1),
      'Answer with the 1 title from this list that fits the user best, one '
      'per line, each shortened to one sentence.',
    );
    final built = buildSearchResult(
      titles: [_title(1), _title(2)],
      pick: 1,
      answerFormat: askAiPickLine(1),
    );
    final message = buildAskAiMessage(
      'Suggest a movie',
      kind: 'movie',
      suggestion: true,
      found: built,
    );
    expect(message, endsWith(askAiPickLine(1)));
    expect(message, isNot(contains('Name exactly')));
    expect(message, isNot(contains('Do not copy')));
  });

  test('the limit and the profile sentence reach the result', () {
    final json = buildSearchResult(
      titles: [for (var i = 1; i <= 20; i++) _title(i)],
      pick: 3,
      answerFormat: 'Pick 3.',
      limit: 12,
      profile: 'The user mostly watches action movies.',
    ).toJson();
    expect(json['found'], 12);
    final keys = json.keys.toList();
    expect(keys.indexOf('user_profile'), lessThan(keys.indexOf('titles')));
    expect(
      buildSearchResult(
        titles: [_title(1)],
        pick: 1,
        answerFormat: '',
      ).toJson().containsKey('user_profile'),
      isFalse,
    );
  });

  test('a result lists at most 30 titles in order', () {
    final json = _result([for (var i = 1; i <= 45; i++) _title(i)]).toJson();
    final titles = json['titles']! as List;
    expect(json['found'], 30);
    expect(titles, hasLength(30));
    expect(titles.first, startsWith('**Title 1** ('));
  });

  test('the encoded result stays under 6,000 characters', () {
    final long = 'word ' * 400;
    final result = buildSearchResult(
      titles: [for (var i = 1; i <= 30; i++) _title(i, overview: long)],
      pick: 5,
      answerFormat: 'Pick 5. Write one per line.',
      liked: [for (var i = 100; i < 110; i++) _title(i)],
      reviewed: [
        for (var i = 200; i < 203; i++)
          _title(i).copyWith(review: long, rating: 5),
      ],
      notes: ['A note.'],
    );
    final json = result.toJson();
    expect(jsonEncode(json).length, lessThanOrEqualTo(6000));
    expect(json['found'], (json['titles']! as List).length);
    expect(json['found'] as int, greaterThan(5));
  });

  test('taste: up to ten likes, reviews cut to 120, none when empty', () {
    final none = _result([_title(1)]).toJson();
    expect(none.containsKey('user_taste'), isFalse);
    expect(none.containsKey('note'), isFalse);
    final result = buildSearchResult(
      titles: [_title(1)],
      pick: 3,
      answerFormat: 'Pick 3.',
      liked: [_title(5)],
      reviewed: [
        _title(6).copyWith(review: 'x ' * 200, rating: 4),
        _title(7).copyWith(review: '   '),
      ],
    );
    final taste = result.toJson()['user_taste']! as Map<String, Object?>;
    expect(taste[likedKey], ['Title 5']);
    final reviews = taste['reviews']! as List;
    expect(reviews, hasLength(1));
    expect((reviews.single as Map)['text'].toString().length, lessThan(125));
    expect((reviews.single as Map)['rating'], 4);
  });

  test('an empty result has a note and no answer format', () {
    final json = buildSearchResult(
      titles: const [],
      pick: 3,
      answerFormat: 'Pick 3.',
      notes: ['Nothing matches.'],
    ).toJson();
    expect(json['found'], 0);
    expect(json['note'], 'Nothing matches.');
    expect(json.containsKey('answer_format'), isFalse);
  });

  test('the turn clock times only the answer that stayed', () {
    final clock = TurnClock()..start();
    clock
      ..chunk()
      ..chunk()
      ..discard();
    expect(clock.chunks, 0);
    expect(clock.firstToken, isNull);
    expect(clock.approximate, isTrue);
    expect(clock.stats(reportedTokens: 90), isNull);
    clock
      ..chunk()
      ..chunk();
    expect(clock.chunks, 2);
    final stats = clock.stats(reportedTokens: 90)!;
    expect(stats.outputTokens, 90);
    expect(stats.estimated, isFalse);
    expect(stats.timeToFirstToken, isNotNull);
    expect(TurnClock().stats(), isNull);
  });
}
