/// One title a caller wants found in the catalog. [key] is the caller's handle.
class TitleMatchQuery {
  const TitleMatchQuery({required this.key, required this.title, this.year});

  final String key;
  final String title;
  final int? year;
}

const _plain = {
  'àáâãäåāăą': 'a',
  'çćĉċč': 'c',
  'ďđ': 'd',
  'èéêëēĕėęě': 'e',
  'ĝğġģ': 'g',
  'ĥħ': 'h',
  'ìíîïĩīĭįı': 'i',
  'ĵ': 'j',
  'ķ': 'k',
  'ĺļľŀł': 'l',
  'ñńņňŉ': 'n',
  'òóôõöøōŏő': 'o',
  'ŕŗř': 'r',
  'śŝşš': 's',
  'ţťŧ': 't',
  'ùúûüũūŭůűų': 'u',
  'ŵ': 'w',
  'ýÿŷ': 'y',
  'źżž': 'z',
  'æ': 'ae',
  'œ': 'oe',
  'ß': 'ss',
};

final _accents = {
  for (final entry in _plain.entries)
    for (final rune in entry.key.runes) String.fromCharCode(rune): entry.value,
};
final _apostrophes = RegExp('[\'\u2018\u2019\u02bc`]');
final _separators = RegExp(r'[^\p{L}\p{N}]+', unicode: true);
const _articles = {'the', 'a', 'an'};

String _words(String title, {required bool keepApostrophe}) {
  final out = StringBuffer();
  for (final rune in title.toLowerCase().runes) {
    final char = String.fromCharCode(rune);
    out.write(_accents[char] ?? char);
  }
  var text = out.toString().replaceAll('&', ' and ');
  text = text.replaceAll(_apostrophes, keepApostrophe ? '' : ' ');
  return text.replaceAll(_separators, ' ').trim();
}

List<String> _withoutArticle(List<String> words) =>
    words.length > 1 && _articles.contains(words.first)
    ? words.sublist(1)
    : words;

/// Case, accents, punctuation, "&" and a leading article do not matter.
String normalizeTitle(String title) =>
    _withoutArticle(_words(title, keepApostrophe: true).split(' '))
        .where((w) => w.isNotEmpty)
        .join(' ');

/// The words full-text search must find; "and" is dropped as "&" is no word.
List<String> titleSearchWords(String title) => [
  for (final word in _withoutArticle(
    _words(title, keepApostrophe: false).split(' '),
  ))
    if (word.isNotEmpty && word != 'and') word,
];

/// A candidate row for [pickTitleMatch].
class MatchRow<T> {
  const MatchRow({
    required this.value,
    required this.type,
    required this.title,
    required this.originalTitle,
    required this.year,
    required this.votes,
  });

  final T value;
  final String type;
  final String title;
  final String? originalTitle;
  final int? year;
  final int votes;
}

const _dominantVotes = 10;

/// The one row [query] stands for, or null. Never a guess: a title with the
/// wrong year only counts when nothing else of the kind competes. With
/// [mostVoted] and no year, a shared name picks the most voted title, of
/// [preferType] when one exists.
MatchRow<T>? pickTitleMatch<T>(
  TitleMatchQuery query,
  Iterable<MatchRow<T>> rows, {
  String? preferType,
  bool mostVoted = false,
}) {
  final wanted = normalizeTitle(query.title);
  if (wanted.isEmpty) return null;
  final named = [
    for (final row in rows)
      if (normalizeTitle(row.title) == wanted ||
          (row.originalTitle != null &&
              normalizeTitle(row.originalTitle!) == wanted))
        row,
  ];
  if (named.isEmpty) return null;
  final year = query.year;
  if (mostVoted && year == null) {
    final ofKind = [
      for (final row in named)
        if (row.type == preferType) row,
    ];
    final pool = ofKind.isEmpty ? named : ofKind;
    return pool.reduce((a, b) => b.votes > a.votes ? b : a);
  }
  if (year == null) {
    if (named.length == 1) return named.single;
    final ofKind = [
      for (final row in named)
        if (row.type == preferType) row,
    ];
    return ofKind.length == 1 ? ofKind.single : null;
  }
  for (final gap in const [0, 1]) {
    final tier = [
      for (final row in named)
        if (row.year != null && (row.year! - year).abs() == gap) row,
    ];
    if (tier.isNotEmpty) return _best(tier, preferType);
  }
  final pool = preferType == null
      ? named
      : [
          for (final row in named)
            if (row.type == preferType) row,
        ];
  if (pool.isEmpty) return null;
  if (pool.length == 1) return pool.single;
  final byVotes = [...pool]..sort((a, b) => b.votes.compareTo(a.votes));
  return byVotes[0].votes > 0 &&
          byVotes[0].votes >= _dominantVotes * byVotes[1].votes
      ? byVotes.first
      : null;
}

MatchRow<T> _best<T>(List<MatchRow<T>> rows, String? preferType) {
  final ofKind = [
    for (final row in rows)
      if (row.type == preferType) row,
  ];
  final pool = ofKind.isEmpty ? rows : ofKind;
  return pool.reduce((a, b) => b.votes > a.votes ? b : a);
}
