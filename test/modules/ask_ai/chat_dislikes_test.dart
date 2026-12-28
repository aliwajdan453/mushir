import 'package:flutter_test/flutter_test.dart';
import 'package:movies_app/modules/ask_ai/models/chat_dislikes.dart';

void main() {
  const gore = {'gore'};

  group('themes', () {
    const cases = <String, Set<String>>{
      "I can't stand gore": gore,
      'I can’t stand gore': gore,
      'i cant stand gore': gore,
      'I hate blood': gore,
      "I don't like violent films": gore,
      'I do not like gore': gore,
      'I dislike gory stuff': gore,
      'no gore please': gore,
      'something without gore': gore,
      'nothing with gore': gore,
      'not too gory': gore,
      'avoid anything bloody': gore,
      'gore scares me': gore,
      'violent films make me sick': gore,
      'bloody scenes makes me sick': gore,
      'I hate clowns': {'clowns'},
      "I can't stand spiders and snakes": {'spiders and snakes'},
      'no zombies': {'zombies'},
      'I hate ghosts': {'ghosts'},
      'nothing with suicide': {'suicide'},
      'avoid rape scenes': {'sexual violence'},
      'no animal cruelty': {'animal cruelty'},
      'I dislike drugs': {'drugs'},
    };
    cases.forEach((message, themes) {
      test(message, () {
        expect(readDislikes(message).addedThemes, themes);
      });
    });
  });

  group('genres and titles', () {
    test('a known genre is a genre, and the word is stripped', () {
      final r = readDislikes("I don't like romance, suggest a thriller");
      expect(r.addedGenres, {'romance'});
      expect(r.stripped, isNot(contains('romance')));
      expect(r.stripped, contains('thriller'));
    });

    test('an unknown genre or a title is no rule', () {
      for (final m in [
        'I hate musicals',
        "I don't like The Notebook",
        'I hate "Scary Movie"',
        "I don't like Scary Movie",
      ]) {
        final r = readDislikes(m);
        expect(r.addedThemes, isEmpty, reason: m);
        expect(r.addedGenres, isEmpty, reason: m);
      }
    });

    test('words that are not dislikes are left alone', () {
      for (final m in [
        'police brutality documentaries',
        'clownfish movies',
        'no more than 2 hours',
        'Suggest 3 scary movies',
      ]) {
        final r = readDislikes(m);
        expect(r.addedThemes, isEmpty, reason: m);
      }
    });
  });

  group('take-backs', () {
    test('fine, not minding, liking and asking take the theme back', () {
      for (final m in [
        'gore is fine',
        "I don't mind gore",
        'I like gore',
        'Suggest a gory movie',
        'no problem with gore',
      ]) {
        final r = readDislikes(m);
        expect(r.takenThemes, gore, reason: m);
        expect(r.addedThemes, isEmpty, reason: m);
      }
    });

    test('asking for a genre takes that genre back', () {
      expect(readDislikes('Suggest 3 scary movies').takenGenres, {'horror'});
    });

    test('a dislike and a request in one message', () {
      final r = readDislikes('I hate gore, suggest something scary');
      expect(r.addedThemes, gore);
      expect(r.takenThemes, isEmpty);
      expect(r.onlyStatement, isFalse);
    });
  });

  group('statements', () {
    test('a dislike alone asks for nothing', () {
      expect(readDislikes("I can't stand gore").onlyStatement, isTrue);
      expect(readDislikes('I hate clowns').onlyStatement, isTrue);
    });

    test('a question or a request is not a statement', () {
      expect(readDislikes('No gore, any ideas?').onlyStatement, isFalse);
      expect(readDislikes('Suggest 3 movies').onlyStatement, isFalse);
      expect(readDislikes('hello').onlyStatement, isFalse);
    });
  });

  group('Dislikes', () {
    test('what was asked for wins, and a reset forgets', () {
      var d = Dislikes.none.after(readDislikes("I can't stand gore"));
      expect(d.themes, gore);
      expect(d.keywords, contains('gore'));
      expect(d.keywords, isNot(contains('clown')));
      d = d.after(readDislikes('I hate clowns'));
      expect(d.themes, {'gore', 'clowns'});
      d = d.after(readDislikes('Suggest a gory movie'));
      expect(d.themes, {'clowns'});
    });

    test('the keyword lists are whole phrases', () {
      expect(dislikeThemes['gore'], contains('blood and gore'));
      expect(dislikeThemes['gore'], isNot(contains('police brutality')));
    });
  });
}
