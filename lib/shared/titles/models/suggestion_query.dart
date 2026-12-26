/// What a list of suggestions for one kind of title must satisfy.
class SuggestionQuery {
  const SuggestionQuery({
    required this.type,
    this.genreGroups = const [],
    this.excludedGenres = const [],
    this.yearFrom,
    this.yearTo,
    this.maxRuntime,
    this.language,
    this.relatedTo,
    this.exclude = const {},
  });

  final String type;

  /// Every group must match; a title matches a group by any genre in it.
  final List<List<int>> genreGroups;
  final List<int> excludedGenres;
  final int? yearFrom;
  final int? yearTo;
  final int? maxRuntime;
  final String? language;

  /// A catalog title whose related titles come first and which is left out.
  final ({int id, String type})? relatedTo;

  /// Ids of this [type] that must not appear.
  final Set<int> exclude;
}
