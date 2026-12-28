import 'package:flutter_test/flutter_test.dart';
import 'package:movies_app/modules/ask_ai/models/search_args.dart';

final _now = DateTime(2026, 6);

SearchArgs _clean(Object? raw) => cleanSearchArgs(raw, now: _now);

void main() {
  group('genres', () {
    final cases = <String, List<String>>{
      'horror': ['horror'],
      'Horror': ['horror'],
      'scary': ['horror'],
      'comedies': ['comedy'],
      'Sci-Fi': ['scifi'],
      'science fiction': ['scifi'],
      'romcom': ['comedy', 'romance'].take(1).toList(),
      'documentaries': ['documentary'],
      'thrillers': ['thriller'],
      'nonsense': [],
      'any': [],
      '': [],
    };
    cases.forEach((input, want) {
      test('"$input" reads as $want', () {
        expect(_clean({'genres': input}).genres, want);
        expect(
          _clean({
            'genres': [input],
          }).genres,
          want,
        );
      });
    });

    test('a string is split on commas, repeats and unknowns drop', () {
      expect(_clean({'genres': 'Horror, comedy, horror, zzz'}).genres, [
        'horror',
        'comedy',
      ]);
    });

    test('at most three, and a genre cannot be wanted and excluded', () {
      expect(
        _clean({'genres': 'horror, comedy, drama, crime, war'}).genres,
        hasLength(3),
      );
      final args = _clean({
        'genres': ['horror', 'comedy'],
        'exclude_genres': 'horror',
      });
      expect(args.genres, ['comedy']);
      expect(args.excludeGenres, ['horror']);
    });
  });

  group('kind', () {
    final cases = <Object?, String?>{
      'movie': 'movie',
      'Movies': 'movie',
      'film': 'movie',
      'tv': 'tv',
      'TV Show': 'tv',
      'shows': 'tv',
      'series': 'tv',
      'both': null,
      'any': null,
      7: null,
      null: null,
    };
    cases.forEach((input, want) {
      test('$input is $want', () => expect(_clean({'kind': input}).kind, want));
    });
  });

  group('years', () {
    final cases = <Map<String, Object?>, (int?, int?)>{
      {'year_from': 2010, 'year_to': 2020}: (2010, 2020),
      {'year_from': '2010', 'year_to': '2020'}: (2010, 2020),
      {'year_from': 2020, 'year_to': 2010}: (2010, 2020),
      {'year_from': 1850}: (null, null),
      {'year_to': 2028}: (null, null),
      {'year_to': 2027}: (null, 2027),
      {'year_from': 'the nineties'}: (null, null),
      {'year_from': 2010.0}: (2010, null),
      {'year_from': true}: (null, null),
    };
    cases.forEach((input, want) {
      test('$input', () {
        final args = _clean(input);
        expect((args.yearFrom, args.yearTo), want);
      });
    });
  });

  group('numbers', () {
    test('minutes are 1 to 600, text allowed', () {
      expect(_clean({'max_minutes': 90}).maxMinutes, 90);
      expect(_clean({'max_minutes': '120 minutes'}).maxMinutes, 120);
      expect(_clean({'max_minutes': 0}).maxMinutes, isNull);
      expect(_clean({'max_minutes': -5}).maxMinutes, isNull);
      expect(_clean({'max_minutes': 9000}).maxMinutes, 600);
      expect(_clean({'max_minutes': 'long'}).maxMinutes, isNull);
    });

    test('count is 1 to 10', () {
      expect(_clean({'count': 3}).count, 3);
      expect(_clean({'count': '4'}).count, 4);
      expect(_clean({'count': 99}).count, 10);
      expect(_clean({'count': 0}).count, isNull);
      expect(_clean({'count': 2.6}).count, 3);
      expect(_clean({'count': double.nan}).count, isNull);
    });
  });

  group('text', () {
    test('blank and placeholder words are ignored', () {
      for (final word in ['', '  ', 'any', 'None', 'null', 'N/A']) {
        final args = _clean({
          'person': word,
          'similar_to': word,
          'language': word,
          'keywords': word,
        });
        expect(args.person, isNull, reason: word);
        expect(args.similarTo, isNull);
        expect(args.language, isNull);
        expect(args.keywords, isEmpty);
        expect(args.hasFilters, isFalse);
      }
    });

    test('long strings are cut to 80 characters', () {
      final args = _clean({'person': 'a' * 200, 'similar_to': 'b' * 81});
      expect(args.person, hasLength(80));
      expect(args.similarTo, hasLength(80));
    });

    test('keywords: a string is split, at most five, lower case', () {
      final args = _clean({'keywords': 'Heist, Ghost,a,b,c,d,e,f'});
      expect(args.keywords, ['heist', 'ghost', 'a', 'b', 'c']);
      expect(
        _clean({
          'keywords': ['Time Travel', 3, null],
        }).keywords,
        ['time travel'],
      );
    });

    test('language: a name, a code, or text around it', () {
      expect(_clean({'language': 'Korean'}).language, 'korean');
      expect(_clean({'language': 'ko'}).language, 'korean');
      expect(_clean({'language': 'in Japanese please'}).language, 'japanese');
      expect(_clean({'language': 'klingon'}).language, isNull);
    });

    test('a list where one string is expected gives its first item', () {
      expect(
        _clean({
          'person': ['Tom Hanks', 'Meg Ryan'],
        }).person,
        'Tom Hanks',
      );
    });
  });

  group('never throws', () {
    final shapes = <Object?>[
      null,
      7,
      'text',
      <Object?>[],
      <Object?>[1, 2],
      <String, Object?>{'genres': 5},
      <String, Object?>{
        'genres': <String, Object?>{'a': 1},
      },
      <String, Object?>{
        'genres': <Object?>[null, <String, Object?>{}, <Object?>[]],
      },
      <String, Object?>{
        'year_from': <String, Object?>{},
        'year_to': <Object?>[],
      },
      <String, Object?>{
        'count': 'x',
        'max_minutes': <Object?>[1],
      },
      <String, Object?>{
        'keywords': <Object?>[<Object?>[], <String, Object?>{}],
      },
      <String, Object?>{
        'kind': <String, Object?>{},
        'person': <String, Object?>{},
        'language': 5,
      },
      <Object?, Object?>{1: 2},
    ];
    for (final shape in shapes) {
      test('$shape', () {
        expect(() => _clean(shape), returnsNormally);
        expect(() => cleanDetailsArgs(shape, now: _now), returnsNormally);
      });
    }
  });

  test('only the kind and the count do not narrow a search', () {
    expect(_clean({'kind': 'movie', 'count': 3}).hasFilters, isFalse);
    expect(_clean({'genres': 'drama'}).hasFilters, isTrue);
    expect(_clean({'max_minutes': 90}).hasFilters, isTrue);
  });

  test('the filters carry the language code', () {
    final filters = _clean({
      'genres': 'horror',
      'language': 'korean',
      'max_minutes': 100,
      'similar_to': 'Parasite',
    }).toFilters();
    expect(filters.language, 'ko');
    expect(filters.maxRuntime, 100);
    expect(filters.like, 'Parasite');
    expect(filters.genres, ['horror']);
  });

  test('details arguments', () {
    final ok = cleanDetailsArgs({'title': ' Heat ', 'year': '1995'}, now: _now);
    expect((ok.title, ok.year), ('Heat', 1995));
    final bad = cleanDetailsArgs({'title': 5, 'year': 3000}, now: _now);
    expect((bad.title, bad.year), (null, null));
  });
}
