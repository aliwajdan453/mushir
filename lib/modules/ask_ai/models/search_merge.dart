import 'dart:convert';

import 'ai_action.dart';
import 'ask_ai_prompt.dart';
import 'ask_filters.dart';
import 'search_args.dart';

/// The search to run, from what the user typed and what the model sent.
class MergedSearch {
  const MergedSearch({
    required this.kind,
    required this.filters,
    required this.count,
    required this.args,
    this.byApp = false,
    this.note,
    this.modelArgs,
  });

  final String kind;
  final AskFilters filters;
  final int count;

  /// The arguments the search really used.
  final Map<String, Object?> args;

  /// The model sent nothing usable, so the app searched for it.
  final bool byApp;

  /// What the app added or changed, in plain words.
  final String? note;

  /// The model's own cleaned arguments, when they differ from [args].
  final Map<String, Object?>? modelArgs;
}

/// What the request says wins field by field; the model fills only the gaps.
/// Its "like" title and language count only when [said] holds those words.
MergedSearch mergeSearch({
  required SearchArgs model,
  required String request,
  required String said,
  required String turnKind,
  AskFilters? previous,
  DateTime? now,
}) {
  final asked = parseAskFilters(request, now: now);
  final explicit = askKindOf(request);
  final kind = explicit != AskKind.any ? explicit : model.kind ?? turnKind;
  final text = said.toLowerCase();
  final genres = asked.like != null || asked.genres.isNotEmpty
      ? asked.genres
      : model.genres;
  final modelLike = model.similarTo;
  final language =
      asked.language ??
      (model.language != null && _hasWord(text, model.language!)
          ? askLanguageCode(model.language!)
          : null);
  final modelPerson = model.person;
  final years = asked.yearFrom != null || asked.yearTo != null;
  var filters = AskFilters(
    genres: genres,
    excluded: {
      for (final g in [...asked.excluded, ...model.excludeGenres])
        if (!genres.contains(g)) g,
    }.toList(),
    yearFrom: years ? asked.yearFrom : model.yearFrom,
    yearTo: years ? asked.yearTo : model.yearTo,
    maxRuntime: asked.maxRuntime ?? model.maxMinutes,
    language: language,
    like:
        asked.like ??
        (modelLike != null && text.contains(modelLike.toLowerCase())
            ? modelLike
            : null),
    person:
        asked.person ??
        (modelPerson != null &&
                modelPerson.toLowerCase() != modelLike?.toLowerCase()
            ? modelPerson
            : null),
    keywords: asked.keywords.isNotEmpty ? asked.keywords : model.keywords,
  );
  if (previous != null) filters = filters.over(previous);
  final count = resolvedSuggestionCount(request, kind, modelCount: model.count);
  final args = searchArgsOf(kind: kind, filters: filters, count: count);
  final modelArgs = searchArgsOf(
    kind: model.kind ?? AskKind.any,
    filters: model.toFilters(),
    count: count,
  );
  final differs = jsonEncode(args) != jsonEncode(modelArgs);
  final silent = !model.hasFilters && !filters.isEmpty;
  return MergedSearch(
    kind: kind,
    filters: filters,
    count: count,
    args: args,
    byApp: silent,
    note: silent ? AiAction.noFiltersNote : _note(modelArgs, args),
    modelArgs: differs ? modelArgs : null,
  );
}

bool _hasWord(String text, String word) =>
    RegExp('\\b${RegExp.escape(word)}').hasMatch(text);

String? _note(Map<String, Object?> model, Map<String, Object?> used) {
  final added = <String>[];
  final changed = <String>[];
  for (final key in used.keys) {
    if (key == 'count' || (key == 'kind' && model[key] == null)) continue;
    final was = model[key];
    if (jsonEncode(was) == jsonEncode(used[key])) continue;
    (was == null ? added : changed).add(_say(key, used[key]));
  }
  return [
    if (added.isNotEmpty) 'App added: ${added.join(', ')}',
    if (changed.isNotEmpty) 'App changed: ${changed.join(', ')}',
  ].join('. ').nullIfEmpty;
}

String _say(String key, Object? value) {
  final text = value is List ? value.join(', ') : '$value';
  return switch (key) {
    'exclude_genres' => 'not $text',
    'similar_to' => 'like $text',
    'year_from' => 'from $text',
    'year_to' => 'to $text',
    'max_minutes' => 'under $text min',
    _ => text,
  };
}

extension on String {
  String? get nullIfEmpty => isEmpty ? null : this;
}
