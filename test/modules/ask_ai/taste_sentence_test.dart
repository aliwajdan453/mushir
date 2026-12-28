import 'package:flutter_test/flutter_test.dart';
import 'package:movies_app/modules/ask_ai/models/taste_sentence.dart';
import 'package:movies_app/shared/titles/models/taste_profile.dart';

const _shows = KindTaste(
  titles: 12,
  genreIds: [18],
  decades: [2010],
  avoidGenreIds: [16, 35],
  avoidDecades: [1980],
  avoidLanguages: ['ja'],
);

const _movies = KindTaste(
  titles: 12,
  genreIds: [28, 12, 878],
  decades: [2020, 2010],
);

void main() {
  test('what the user watches and what they skip', () {
    final text = tasteSentence(const TasteProfile(tv: _shows), 'tv');
    expect(
      text,
      'The user mostly watches drama shows from the 2010s. '
      'They usually skip animation and comedy shows, Japanese titles and '
      'titles from the 1980s.',
    );
  });

  test('the sentence of the kind searched, both when open', () {
    const profile = TasteProfile(movie: _movies, tv: _shows);
    expect(
      tasteSentence(profile, 'movie'),
      'The user mostly watches action, adventure and science fiction movies '
      'from the 2010s and 2020s.',
    );
    final both = tasteSentence(profile, 'any')!;
    expect(both, contains('movies'));
    expect(both, contains('shows'));
    expect(both.length, lessThanOrEqualTo(300));
  });

  test('nothing is said when there is nothing', () {
    expect(tasteSentence(TasteProfile.empty, 'any'), isNull);
    expect(tasteSentence(const TasteProfile(movie: _movies), 'tv'), isNull);
    const noSkips = KindTaste(titles: 12, genreIds: [18]);
    expect(
      tasteSentence(const TasteProfile(tv: noSkips), 'tv'),
      'The user mostly watches drama shows.',
    );
  });

  test('what the request asks for is not called skipped', () {
    const profile = TasteProfile(tv: _shows);
    final anime = tasteSentence(profile, 'tv', request: 'some anime please')!;
    expect(anime, isNot(contains('animation')));
    expect(anime, contains('comedy shows'));
    final japanese = tasteSentence(
      profile,
      'tv',
      request: 'Japanese shows from the 80s',
    )!;
    expect(japanese, isNot(contains('Japanese')));
    expect(japanese, isNot(contains('1980s')));
    expect(japanese, contains('animation and comedy'));
    final comedy = tasteSentence(profile, 'tv', request: 'a funny show')!;
    expect(comedy, contains('They usually skip animation shows'));
    expect(comedy, isNot(contains('comedy')));
  });

  test('everything asked for leaves no skip sentence', () {
    const profile = TasteProfile(
      tv: KindTaste(titles: 12, genreIds: [18], avoidGenreIds: [16]),
    );
    expect(
      tasteSentence(profile, 'tv', request: 'a cartoon show'),
      'The user mostly watches drama shows.',
    );
  });
}
