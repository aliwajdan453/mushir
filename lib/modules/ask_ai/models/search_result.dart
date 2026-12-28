import 'dart:convert';

import '../../../shared/titles/models/genre_labels.dart';
import '../../../shared/titles/models/title_view.dart';
import 'text_cut.dart';

const _defaultTitles = 30;
const _maxChars = 6000;
const _plotChars = 140;
const _reviewChars = 120;
const _genresShown = 3;
final _endsSentence = RegExp(r'[.!?]$');

/// A title the catalog lists, by id and kind.
typedef ResultKey = ({int id, String type});

/// One reply line for [t]: bold name, year, plot, the watched title behind it
/// ([because]), the watchlist, then genres and length.
String titleLine(TitleView t, {String? because}) {
  final seasons = t.seasons;
  final length = t.type == 'tv'
      ? (seasons == null
            ? null
            : '$seasons ${seasons == 1 ? 'season' : 'seasons'}')
      : (t.runtime == null ? null : '${t.runtime} min');
  final head = t.year == null ? '**${t.title}**' : '**${t.title}** (${t.year})';
  final meta = [
    t.genreIds.take(_genresShown).map(genreLabel).join(', '),
    ?length,
  ].where((p) => p.isNotEmpty).join(', ');
  final plot = cutAtSentence(t.overview, _plotChars);
  final body = [
    if (plot.isNotEmpty) _sentence(plot),
    if (because != null) 'Because you watched $because.',
    if (t.watchlisted) 'On your watchlist.',
    if (meta.isNotEmpty) '($meta)',
  ].join(' ');
  return body.isEmpty ? head : '$head - $body';
}

String _sentence(String text) =>
    _endsSentence.hasMatch(text) || text.endsWith('...') ? text : '$text.';

/// What one search found, ready for the model.
class SearchResult {
  const SearchResult({
    required this.lines,
    required this.pick,
    required this.answerFormat,
    this.profile,
    this.liked = const [],
    this.reviews = const [],
    this.notes = const [],
  });

  /// The title lines, best match first.
  final List<String> lines;

  /// How many titles the reply should name.
  final int pick;

  /// The sentence that tells the model how to write the answer.
  final String answerFormat;

  /// What the user mostly watches, in one sentence.
  final String? profile;

  /// Names of the user's liked titles, without years.
  final List<String> liked;
  final List<Map<String, Object?>> reviews;
  final List<String> notes;

  int get count => lines.length;

  bool get hasTaste => liked.isNotEmpty || reviews.isNotEmpty;

  /// The same titles with no taste and no notes.
  SearchResult titlesOnly() =>
      SearchResult(lines: lines, pick: pick, answerFormat: answerFormat);

  SearchResult _withLines(List<String> shown) => SearchResult(
    lines: shown,
    pick: pick,
    answerFormat: answerFormat,
    profile: profile,
    liked: liked,
    reviews: reviews,
    notes: notes,
  );

  /// Taste comes first, labelled so it is not read as options.
  Map<String, Object?> toJson() => {
    'found': lines.length,
    if (profile != null) 'user_profile': profile,
    if (hasTaste)
      'user_taste': {
        if (liked.isNotEmpty) likedKey: liked,
        if (reviews.isNotEmpty) 'reviews': reviews,
      },
    'titles': lines,
    if (notes.isNotEmpty) 'note': notes.join(' '),
    if (lines.isNotEmpty) 'answer_format': answerFormat,
  };
}

/// The key of the titles the user already loved, which are not options.
const likedKey = 'already_watched_and_loved_do_not_suggest';

/// [titles] best first as lines (at most [limit]), with the user's taste.
/// [because] names the watched title behind a pick.
SearchResult buildSearchResult({
  required List<TitleView> titles,
  required int pick,
  required String answerFormat,
  int limit = _defaultTitles,
  Map<ResultKey, String> because = const {},
  String? profile,
  List<TitleView> liked = const [],
  List<TitleView> reviewed = const [],
  List<String> notes = const [],
}) {
  final shown = titles.take(limit).toList();
  var result = SearchResult(
    lines: [
      for (final t in shown)
        titleLine(t, because: because[(id: t.id, type: t.type)]),
    ],
    pick: pick,
    answerFormat: answerFormat,
    profile: profile,
    liked: [for (final t in liked) t.title],
    reviews: [
      for (final t in reviewed)
        if ((t.review ?? '').trim().isNotEmpty)
          {
            'title': t.title,
            'rating': ?t.rating,
            'text': cutAtWord(t.review!, _reviewChars),
          },
    ],
    notes: notes,
  );
  // The model gets exactly the lines that fit, and the caller counts those.
  while (result.count > 1 && jsonEncode(result.toJson()).length > _maxChars) {
    result = result._withLines(result.lines.sublist(0, result.count - 1));
  }
  return result;
}
