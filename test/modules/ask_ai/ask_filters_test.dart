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

  test('maximum length in minutes and hours', () {
    expect(parse('under 90 minutes').maxRuntime, 90);
    expect(parse('less than 2 hours').maxRuntime, 120);
    expect(parse('under an hour and a half').maxRuntime, 90);
    expect(parse('max 100 min').maxRuntime, 100);
    expect(parse('under 1.5 hours').maxRuntime, 90);
    expect(parse('under an hour').maxRuntime, 60);
    expect(parse('a short movie under 80 minutes').maxRuntime, 80);
    expect(parse('under 2020').maxRuntime, isNull);
  });

  test('with, starring and by name a person; filler does not', () {
    expect(parse('movies with Tom Hanks').person, 'Tom Hanks');
    expect(
      parse('something starring Tom Hanks and Meg Ryan').person,
      'Tom Hanks',
    );
    expect(parse('starring tom hanks').person, 'tom hanks');
    expect(
      parse('films directed by christopher nolan').person,
      'christopher nolan',
    );
    expect(parse('Directed by Nolan, please').person, 'Nolan');
    expect(
      parse('a thriller by Christopher Nolan').person,
      'Christopher Nolan',
    );
    expect(parse('Best Christopher Nolan movies').person, 'Christopher Nolan');
    expect(parse('best Tom Hanks films').person, 'Tom Hanks');
    expect(parse('Suggest Tom Hanks movies').person, 'Tom Hanks');
    expect(parse('Best Marvel movies').person, 'Marvel');
    expect(
      parse('Jean-Claude Van Damme movies').person,
      'Jean-Claude Van Damme',
    );
    for (final filler in [
      'something with a twist ending',
      'a movie to watch with my parents',
      'movies with Netflix vibes',
      'a show by the sea',
      'Best Korean movies',
      'Recommend Horror Movies',
      'Suggest Some Movies',
      'movies with Korean Actors',
      'starring in comedies',
    ]) {
      expect(parse(filler).person, isNull, reason: filler);
    }
    expect(parse('movies with Tom Hanks').genres, isEmpty);
  });

  test('a person and a liked title in one request', () {
    final f = parse('movies like Heat with Al Pacino');
    expect(f.like, 'Heat');
    expect(f.person, 'Al Pacino');
  });

  test('lowercase "the" is part of a liked title, filler is not', () {
    expect(parse('movies like the godfather').like, 'the godfather');
    expect(parse('shows like the office').like, 'the office');
    expect(parse('something like the one you gave me').like, isNull);
    expect(parse('like the other one').like, isNull);
    expect(parse('like the').like, isNull);
    expect(parse('I like comedies').like, isNull);
  });

  test('titles with in, from, with, and, for keep their words', () {
    expect(
      parse('movies like Lost in Translation').like,
      'Lost in Translation',
    );
    expect(
      parse('movies like Escape from New York').like,
      'Escape from New York',
    );
    expect(parse('like Beauty and the Beast').like, 'Beauty and the Beast');
    expect(parse('movies like Dances with Wolves').like, 'Dances with Wolves');
    expect(parse('Shows like Breaking Bad but funnier').like, 'Breaking Bad');
    final dated = parse('movies like Heat from the 90s');
    expect(dated.like, 'Heat');
    expect(dated.yearFrom, 1990);
    expect(dated.yearTo, 1999);
  });

  test('words of the liked title are no filters', () {
    final f = parse('Shows like Modern Family');
    expect(f.like, 'Modern Family');
    expect(f.genres, isEmpty);
    expect(f.yearFrom, isNull);
    expect(parse('movies like Scary Movie').genres, isEmpty);
    expect(parse('movies like Heat but funny').genres, ['comedy']);
    expect(parse('movies like Old Boy, Korean').language, 'ko');
  });

  test('shows without a TMDB genre ask by keywords', () {
    final horror = parse('scary TV shows').queryFor('tv');
    expect(horror.genreGroups, isEmpty);
    expect(
      horror.keywords,
      containsAll(['horror', 'supernatural', 'ghost', 'haunted', 'vampire']),
    );
    expect(parse('scary movies').queryFor('movie').keywords, isEmpty);
    expect(parse('scary movies').queryFor('movie').genreGroups, [
      [27],
    ]);
    expect(
      parse('thriller series').queryFor('tv').keywords,
      contains('thriller'),
    );
    expect(
      parse('romantic shows').queryFor('tv').keywords,
      contains('romance'),
    );
    expect(
      parse('history series').queryFor('tv').keywords,
      contains('history'),
    );
    expect(parse('funny shows').queryFor('tv').keywords, isEmpty);
  });

  test('romantic comedies from the 90s', () {
    final f = parse('Suggest 5 romantic comedies from the 90s');
    expect(f.genres, ['romance', 'comedy']);
    expect(f.yearFrom, 1990);
    expect(parse('romcoms').genres, ['comedy', 'romance']);
  });

  test('person and keywords take part in empty, relax and follow-ups', () {
    expect(const AskFilters(person: 'X').isEmpty, isFalse);
    expect(const AskFilters(keywords: ['ghost']).isEmpty, isFalse);
    var f = const AskFilters(
      person: 'Tom Hanks',
      keywords: ['ghost'],
      maxRuntime: 90,
      yearFrom: 2000,
      language: 'ko',
      genres: ['drama', 'crime'],
      excluded: ['war'],
    );
    final labels = <String>[];
    while (true) {
      final step = f.relaxStep();
      if (step == null) break;
      labels.add(step.label);
      f = step.filters;
    }
    expect(labels, ['keywords', 'length', 'year', 'language', 'second genre']);
    expect(f.person, 'Tom Hanks');
    expect(f.excluded, ['war']);
    expect(f.relaxed(), isNull);
    final over = const AskFilters(keywords: ['b'])
        .over(const AskFilters(person: 'Al', keywords: ['a']));
    expect(over.person, 'Al');
    expect(over.keywords, ['a', 'b']);
    final q = const AskFilters(person: 'Al', keywords: ['a']).queryFor('movie');
    expect(q.person, 'Al');
    expect(q.keywords, ['a']);
    expect(const AskFilters(person: 'Al').withoutPerson().person, isNull);
  });

  test('genre and language names are public', () {
    expect(askGenreNames, containsAll(['horror', 'scifi', 'comedy']));
    expect(askLanguageNames, containsAll(['korean', 'hindi']));
    expect(askLanguageCode('Korean'), 'ko');
    expect(askLanguageCode('klingon'), isNull);
  });

  test('capital It ending the phrase is a title, lower case is filler', () {
    expect(parse('Movies like It').like, 'It');
    expect(parse('movies like It?').like, 'It');
    expect(parse('movies like it').like, isNull);
    expect(parse('shows like it but funnier').like, isNull);
  });
}
