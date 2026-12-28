import 'ask_filters.dart';

/// Themes a user may not want, with the catalog keywords that mark a title.
const dislikeThemes = <String, List<String>>{
  'gore': [
    'gore',
    'blood and gore',
    'splatter',
    'splatter horror',
    'slasher',
    'torture',
    'body horror',
    'sadism',
    'sadistic horror',
    'extreme violence',
    'brutal violence',
    'cannibal',
    'cannibalism',
    'decapitation',
    'dismemberment',
    'mutilation',
    'animal mutilation',
  ],
  'ghosts': [
    'ghost',
    'haunted house',
    'haunting',
    'vengeful ghost',
    'possession',
    'demonic possession',
    'demon',
  ],
  'zombies': ['zombie', 'zombie apocalypse', 'zombie horror'],
  'clowns': ['clown', 'evil clown', 'killer clown'],
  'spiders and snakes': ['spider', 'giant spider', 'snake', 'giant snake'],
  'sexual violence': [
    'rape',
    'sexual abuse',
    'sexual assault',
    'sexual violence',
    'rape and revenge',
    'attempted rape',
    'gang rape',
    'rape victim',
    'child sexual abuse',
    'childhood sexual abuse',
  ],
  'suicide': ['suicide', 'suicide attempt', 'teen suicide'],
  'animal cruelty': [
    'animal cruelty',
    'animal abuse',
    'animal death',
    'animal mutilation',
  ],
  'drugs': [
    'drugs',
    'drug addiction',
    'drug abuse',
    'drug use',
    'drug dealer',
    'drug trafficking',
  ],
};

RegExp _w(String words) => RegExp('\\b(?:$words)\\b');

final _themeWords = <String, RegExp>{
  'gore': _w(
    r'gor(?:e|y|ey|iest)|bloody|blood(?:shed)?|violent|violence|splatter|gruesome',
  ),
  'ghosts': _w(
    r'ghosts?|haunted|haunting|possession|possessed|demons?|demonic',
  ),
  'zombies': _w(r'zombies?|undead'),
  'clowns': _w(r'clowns?'),
  'spiders and snakes': _w(r'spiders?|snakes?|arachnophobia'),
  'sexual violence': _w(r'rape|raping|sexual (?:violence|abuse|assault)'),
  'suicide': _w(r'suicid\w*'),
  'animal cruelty': _w(
    r'animal (?:cruelty|abuse|deaths?)|animals? (?:dying|being (?:hurt|killed))|dog dies|pets? dying',
  ),
  'drugs': _w(r'drugs?|narcotics'),
};

final _quotes = RegExp('["“”]');
final _clause = RegExp(r'[^.,;!?\n]+');
final _capital = RegExp(r'\b[A-Z][a-z]');
final _wordOf = RegExp(r"[A-Za-z]+");
final _curlyQuote = RegExp('[’‘`]');
final _upperStart = RegExp('^[A-Z]');
const _adverb = r"(?:really |just |absolutely |actually |totally )?";
final _trigger = RegExp(
  "\\b(?:$_adverb(?:can'?t|cannot|can not) (?:stand|bear|handle|watch|take)"
  '|$_adverb(?:hate|hates|dislike|detest|despise|loathe)'
  "|(?:don'?t|do not) (?:really |much )?(?:like|enjoy|want|care for)"
  '|nothing with|not too|nothing too|too|avoid|without|no)\\b',
);
final _fine = RegExp(
  r"\b(?:no problem with|don'?t mind|do not mind|fine with|ok with|okay with|not bothered by)\b",
);
final _scaresMe = RegExp(
  r'\b(?:scares?|terrifies|creeps? me out|grosses? me out|disgusts|freaks? me out)\b(?: me)?|\bmakes? me (?:sick|queasy|uncomfortable|feel sick)\b',
);
final _cut = RegExp(
  r'\b(?:but|suggest|recommend|give me|show me|find me|i want|i need|please)\b',
);
final _asks = RegExp(
  r'\b(?:suggest|recommend|give|show|find|something|anything|any|another|more|pick|ideas?|options?|watch|looking|want|need|movies?|films?|shows?|series|tv|tonight|what|which|how about)\b|\?',
);

/// What one message says about dislikes.
class DislikeReading {
  const DislikeReading({
    this.addedThemes = const {},
    this.addedGenres = const {},
    this.takenThemes = const {},
    this.takenGenres = const {},
    this.stripped = '',
    this.onlyStatement = false,
  });

  final Set<String> addedThemes;
  final Set<String> addedGenres;

  /// Themes and genres the message asks for or says are fine.
  final Set<String> takenThemes;
  final Set<String> takenGenres;

  /// The message without the genre words that are disliked, for the filters.
  final String stripped;

  /// A dislike and nothing else: no request to answer yet.
  final bool onlyStatement;
}

/// The dislikes of a chat, and what to leave out of searches because of them.
class Dislikes {
  const Dislikes({this.themes = const {}, this.genres = const {}});

  static const none = Dislikes();

  final Set<String> themes;

  /// Genre concepts, as in [askGenreNames].
  final Set<String> genres;

  bool get isEmpty => themes.isEmpty && genres.isEmpty;

  /// The catalog keywords of every disliked theme.
  List<String> get keywords => [for (final t in themes) ...dislikeThemes[t]!];

  /// What changes when [reading] is added; what was asked for wins.
  Dislikes after(DislikeReading reading) => Dislikes(
    themes: {...themes, ...reading.addedThemes}..removeAll(reading.takenThemes),
    genres: {...genres, ...reading.addedGenres}..removeAll(reading.takenGenres),
  );
}

/// Reads dislikes, and take-backs, from one user [message].
DislikeReading readDislikes(String message) {
  final text = message.toLowerCase().replaceAll(_curlyQuote, "'");
  // Offsets are only shared when lower-casing kept the length.
  final same = text.length == message.length;
  final addedThemes = <String>{};
  final addedGenres = <String>{};
  final remaining = StringBuffer();
  final strip = <({int start, int end})>[];
  for (final clause in _clause.allMatches(text)) {
    final part = clause[0]!;
    final base = clause.start;
    final fine = _fine.firstMatch(part);
    final trigger = fine == null ? _trigger.firstMatch(part) : null;
    final scares = trigger == null && fine == null
        ? _scaresMe.firstMatch(part)
        : null;
    int from;
    int to;
    if (trigger != null) {
      from = trigger.end;
      to = part.length;
      final cut = _cut.firstMatch(part.substring(from));
      if (cut != null) to = from + cut.start;
      remaining
        ..write(' ')
        ..write(part.substring(0, trigger.start))
        ..write(' ')
        ..write(part.substring(to));
    } else if (scares != null) {
      from = 0;
      to = scares.start;
      remaining
        ..write(' ')
        ..write(part.substring(scares.end));
    } else {
      remaining
        ..write(' ')
        ..write(part);
      continue;
    }
    final said = part.substring(from, to);
    final original = same ? message.substring(base + from, base + to) : said;
    final themes = {
      for (final e in _themeWords.entries)
        if (e.value.hasMatch(said)) e.key,
    };
    final genres = askGenreWords(said);
    if (_isTitle(original, themes, genres)) continue;
    addedThemes.addAll(themes);
    for (final g in genres) {
      addedGenres.add(g.genre);
      strip.add((start: base + from + g.start, end: base + from + g.end));
    }
  }
  final rest = remaining.toString();
  final takenThemes = {
    for (final e in _themeWords.entries)
      if (e.value.hasMatch(rest)) e.key,
  };
  final takenGenres = {for (final g in askGenreWords(rest)) g.genre};
  var stripped = message;
  if (same) {
    for (final cut in [...strip]..sort((a, b) => b.start.compareTo(a.start))) {
      stripped = stripped.replaceRange(cut.start, cut.end, ' ');
    }
  }
  final added = {...addedThemes, ...addedGenres}.isNotEmpty;
  return DislikeReading(
    addedThemes: addedThemes,
    addedGenres: addedGenres,
    takenThemes: takenThemes,
    takenGenres: takenGenres,
    stripped: stripped,
    onlyStatement: added && !_asks.hasMatch(rest),
  );
}

/// A name written with capitals ("The Notebook"), or in quotes, is a title,
/// not a theme or genre.
bool _isTitle(
  String said,
  Set<String> themes,
  List<({String genre, int start, int end})> genres,
) {
  if (_quotes.hasMatch(said)) return true;
  if (_capital.allMatches(said).length < 2) return false;
  final lower = said.toLowerCase();
  final known = {
    for (final m in _themeWords.values)
      for (final w in m.allMatches(lower)) w[0]!,
    for (final g in genres) lower.substring(g.start, g.end),
  };
  return _wordOf
      .allMatches(said)
      .any(
        (w) =>
            _upperStart.hasMatch(w[0]!) && !known.contains(w[0]!.toLowerCase()),
      );
}
