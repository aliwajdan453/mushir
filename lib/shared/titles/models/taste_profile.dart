/// What one kind of title shows about the user's taste.
class KindTaste {
  const KindTaste({
    this.titles = 0,
    this.genreIds = const [],
    this.decades = const [],
    this.people = const [],
    this.avoidGenreIds = const [],
    this.avoidDecades = const [],
    this.avoidLanguages = const [],
  });

  /// How many liked titles of this kind were counted.
  final int titles;

  /// The most common genres, most common first.
  final List<int> genreIds;

  /// The most common decades as their first year, most common first.
  final List<int> decades;

  /// Cast or directors in at least [minPersonTitles] liked titles.
  final List<String> people;

  /// Genres, decades and original languages the user rejects far more than
  /// they like, most rejected first. Empty without enough history.
  final List<int> avoidGenreIds;
  final List<int> avoidDecades;
  final List<String> avoidLanguages;

  static const empty = KindTaste();

  bool get isEmpty => titles == 0;
}

/// Likes come from watched titles not rated 1 to 3, and favorites; what to
/// avoid comes from titles marked not interested or rated 1 to 2.
class TasteProfile {
  const TasteProfile({this.movie = KindTaste.empty, this.tv = KindTaste.empty});

  final KindTaste movie;
  final KindTaste tv;

  static const empty = TasteProfile();

  bool get isEmpty => movie.isEmpty && tv.isEmpty;
}

/// Fewer liked titles of a kind than this say too little to profile.
const minProfileTitles = 10;
const minPersonTitles = 4;
const minRejectedTitles = 30;
const minAvoidTitles = 15;
