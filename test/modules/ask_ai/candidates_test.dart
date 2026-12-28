import 'package:flutter_test/flutter_test.dart';
import 'package:movies_app/modules/ask_ai/models/candidate_draw.dart';
import 'package:movies_app/modules/ask_ai/models/candidate_match.dart';
import 'package:movies_app/modules/ask_ai/models/reply_parts.dart';
import 'package:movies_app/modules/ask_ai/models/title_ref.dart';

TitleRef ref(int id, String title, int? year, {String type = 'movie'}) =>
    TitleRef(id: id, type: type, title: title, year: year);

ReplyTitle written(String title, int? year) =>
    ReplyTitle(title: title, year: year, reason: '');

void main() {
  test('interleave alternates and keeps the rest', () {
    expect(
      interleave([
        [1, 2, 3],
        [10],
      ]),
      [1, 10, 2, 3],
    );
  });

  group('mapping a written title to an offered one', () {
    final offered = [
      ref(1, 'The Grinch Stole Christmas', 2000),
      ref(2, 'Heat', 1995),
      ref(3, 'Heat', 1986),
      ref(4, 'Dune: Part Two', 2024),
      ref(5, 'Fast & Furious', 2009),
    ];

    test('the same name, even with another article or punctuation', () {
      expect(mapToCandidate(written('Heat', 1995), offered)?.id, 2);
      expect(mapToCandidate(written('heat', 1986), offered)?.id, 3);
      expect(mapToCandidate(written('Dune - Part Two', 2024), offered)?.id, 4);
      expect(mapToCandidate(written('Fast and Furious', 2009), offered)?.id, 5);
    });

    test('a wrong year on an exact name still maps', () {
      expect(mapToCandidate(written('Dune: Part Two', 2021), offered)?.id, 4);
    });

    test('a name that holds or is held, in the same year', () {
      expect(
        mapToCandidate(
          written('How the Grinch Stole Christmas', 2000),
          offered,
        )?.id,
        1,
      );
      expect(mapToCandidate(written('Dune', 2024), offered)?.id, 4);
    });

    test('never a guess', () {
      expect(
        mapToCandidate(
          written('How the Grinch Stole Christmas', 2001),
          offered,
        ),
        isNull,
      );
      expect(
        mapToCandidate(
          written('How the Grinch Stole Christmas', null),
          offered,
        ),
        isNull,
      );
      expect(mapToCandidate(written('Heat', 1995), const []), isNull);
      final twins = [ref(7, 'Dune One', 2000), ref(8, 'Dune Two', 2000)];
      expect(mapToCandidate(written('Dune', 2000), twins), isNull);
    });
  });

  test('offered titles round-trip through the stored list', () {
    final json = [
      ref(1, 'Heat', 1995).toJson(),
      {'id': 2, 'type': 'movie', 'title': 'Watched', 'year': 1, 'rating': 5},
    ];
    final stored = '[${json.map(_encode).join(',')}]';
    final back = TitleRef.offeredIn(stored);
    expect(back, hasLength(1));
    expect(back.single.title, 'Heat');
    expect(back.single.year, 1995);
    expect(TitleRef.offeredIn('not json'), isEmpty);
  });
}

String _encode(Map<String, Object?> m) =>
    '{${m.entries.map((e) => '"${e.key}":${e.value is String ? '"${e.value}"' : e.value}').join(',')}}';
