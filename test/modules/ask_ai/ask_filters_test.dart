import 'package:flutter_test/flutter_test.dart';
import 'package:movies_app/modules/ask_ai/models/ask_filters.dart';

final _now = DateTime(2026, 6);

AskFilters parse(String text) => parseAskFilters(text, now: _now);

void main() {
  test('genre words map to genres, two genres means both', () {
    expect(parse('something funny').genres, ['comedy']);
    expect(parse('a scary movie').genres, ['horror']);
    expect(parse('romantic sci-fi').genres, ['romance', 'scifi']);
    expect(parse('sci-fi and romantic').genres, ['scifi', 'romance']);
    expect(
      parse('cartoons for kids').genres,
      containsAll(['animation', 'family']),
    );
    expect(parse('a good documentary').genres, ['documentary']);
    expect(parse('western or crime').genres, ['western', 'crime']);
    expect(parse('suggest 5 movies').genres, isEmpty);
  });

  test('negated genres are excluded, not wanted', () {
    final f = parse('a comedy but not scary');
    expect(f.genres, ['comedy']);
    expect(f.excluded, ['horror']);
    expect(parse('no horror please').excluded, ['horror']);
    expect(parse('something without war').genres, isEmpty);
    expect(parse('a drama, not about war').excluded, ['war']);
  });

  test('genres use the ids of the kind asked', () {
    const f = AskFilters(genres: ['scifi', 'horror', 'action']);
    expect(f.queryFor('movie').genreGroups, [
      [878],
      [27],
      [28],
    ]);
    expect(f.queryFor('tv').genreGroups, [
      [10765],
      [10759],
    ]);
    expect(
      const AskFilters(excluded: ['horror', 'war'])
          .queryFor('tv')
          .excludedGenres,
      [10768],
    );
  });

  test('decades, years and recency', () {
    expect(parse('90s movies').yearFrom, 1990);
    expect(parse('90s movies').yearTo, 1999);
    expect(parse("something from the '80s").yearFrom, 1980);
    expect(parse('2000s comedies').yearTo, 2009);
    expect(parse('from 2010').yearFrom, 2010);
    expect(parse('from 2010').yearTo, isNull);
    expect(parse('before 2000').yearTo, 1999);
    expect(parse('before 2000').yearFrom, isNull);
    expect(parse('between: since 2005 before 2015').yearFrom, 2005);
    expect(parse('a 1995 film').yearFrom, 1995);
    expect(parse('a 1995 film').yearTo, 1995);
    expect(parse('something new').yearFrom, 2024);
    expect(parse('recent shows').yearFrom, 2024);
    expect(parse('something to watch').yearFrom, isNull);
  });

  test('length and language', () {
    expect(parse('something short').maxRuntime, 99);
    expect(parse('something shorter').maxRuntime, 99);
    expect(parse('a long one').maxRuntime, isNull);
    expect(parse('Korean thrillers').language, 'ko');
    expect(parse('a hindi movie').language, 'hi');
    expect(parse('Japanese anime shows').language, 'ja');
    expect(parse('Turkish dramas').language, 'tr');
    expect(parse('urdu series').language, 'ur');
    expect(parse('French Connection').language, 'fr');
  });

  test('tv ignores the length rule', () {
    expect(parse('short').queryFor('tv').maxRuntime, isNull);
    expect(parse('short').queryFor('movie').maxRuntime, 99);
  });

  test('like X names the title', () {
    expect(parse('movies like Heat').like, 'Heat');
    expect(parse('Something similar to "The Matrix"').like, 'The Matrix');
    expect(parse('shows like Severance, but funny').like, 'Severance');
    expect(parse('a movie like Dune: Part Two?').like, 'Dune: Part Two');
    expect(parse('something like this').like, isNull);
    expect(parse('I like Heat').like, 'Heat');
    expect(parse('a good comedy').like, isNull);
  });

  test('a follow-up keeps earlier filters and adds its own', () {
    final first = parse('scary Korean movies from 2010');
    final next = parse('something shorter').over(first);
    expect(next.genres, ['horror']);
    expect(next.language, 'ko');
    expect(next.yearFrom, 2010);
    expect(next.maxRuntime, 99);
    final changed = parse('90s ones').over(first);
    expect(changed.yearFrom, 1990);
    expect(changed.yearTo, 1999);
    final more = parse('and a comedy').over(first);
    expect(more.genres, ['horror', 'comedy']);
    expect(parse('another one').over(parse('movies like Heat')).like, 'Heat');
  });

  test(
    'relaxing drops length, year, language, second genre, in that order',
    () {
      var f = parse('scary comedy Korean from 2010 short, not war');
      final steps = <String>[];
      while (true) {
        final next = f.relaxed();
        if (next == null) break;
        steps.add(
          [
            if (next.maxRuntime == null && f.maxRuntime != null) 'length',
            if (next.yearFrom == null && f.yearFrom != null) 'year',
            if (next.language == null && f.language != null) 'language',
            if (next.genres.length < f.genres.length) 'genre',
          ].join(),
        );
        f = next;
      }
      expect(steps, ['length', 'year', 'language', 'genre']);
      expect(f.genres, hasLength(1));
      expect(f.excluded, ['war']);
    },
  );
}
