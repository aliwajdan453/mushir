import 'dart:math' show min;

import '../../../shared/titles/models/title_match.dart';
import '../../../shared/titles/models/title_view.dart';
import '../../../shared/titles/repo/title_repository.dart';
import '../models/ask_ai_prompt.dart';
import '../models/ask_filters.dart';
import '../models/candidate_draw.dart';

const _enough = 15;
const _enoughAnchored = 8;
const _likeWords = 8;
const _enoughPerson = 5;
const _connectors = {
  'in',
  'from',
  'with',
  'and',
  'for',
  'that',
  'set',
  'on',
  'about',
};

typedef TitleKey = ({int id, String type});

/// What one search found, and what the finder had to do to find it.
class CandidateResult {
  const CandidateResult({
    required this.titles,
    this.relaxed = const [],
    this.likeNotFound = false,
    this.anchor,
    this.unknownPerson,
    this.exactCount = 0,
    this.because = const {},
  });

  final List<TitleView> titles;

  /// The rules dropped to find enough titles, in order, in plain words.
  final List<String> relaxed;

  /// A "like" title was asked for and is not in the catalog.
  final bool likeNotFound;

  /// The catalog title the results are related to, when one was found.
  final TitleView? anchor;

  /// A person that no catalog title lists; the search ran without them.
  final String? unknownPerson;

  /// How many of the first [titles] pass every filter, without relaxing.
  final int exactCount;

  /// For a returned title, the liked title that pulled it in most. Empty for
  /// titles from the popularity top-up, and for "like X" searches.
  final Map<TitleKey, String> because;
}

/// Picks the titles the model may choose from for one suggestion request.
class CandidateFinder {
  const CandidateFinder(this._repo);

  final TitleRepository _repo;

  /// The best [limit] titles minus [suggested], relaxing filters softest first;
  /// the person and excluded genres are never relaxed.
  Future<CandidateResult> find({
    required String kind,
    required AskFilters filters,
    required Set<TitleKey> suggested,
    int limit = 30,
  }) async {
    String? unknownPerson;
    var current = filters;
    final person = filters.person;
    if (person != null && !await _repo.hasPerson(person)) {
      unknownPerson = person;
      current = filters.withoutPerson();
    }
    final like = current.like;
    final anchorTitle = like == null ? null : await _anchor(like, kind);
    final anchor = anchorTitle == null
        ? null
        : (id: anchorTitle.id, type: anchorTitle.type);
    final types = anchor != null
        ? [anchor.type]
        : kind == AskKind.any
        ? const [AskKind.movie, AskKind.tv]
        : [kind];
    final enough = current.person != null
        ? _enoughPerson
        : anchor != null
        ? _enoughAnchored
        : _enough;
    Future<List<TitleView>> run(AskFilters f) async => interleave(
      await Future.wait([
        for (final type in types)
          _repo.suggestionCandidates(
            f.queryFor(
              type,
              exclude: {
                for (final s in suggested)
                  if (s.type == type) s.id,
              },
              relatedTo: anchor,
            ),
          ),
      ]),
    );
    final exact = await run(current);
    final seen = {for (final t in exact) '${t.type}:${t.id}'};
    final extras = <TitleView>[];
    final relaxed = <String>[];
    var step = current.relaxStep();
    while (exact.length + extras.length < enough && step != null) {
      current = step.filters;
      // Shows have no length rule, so dropping it changes nothing.
      if (step.label != 'length' || types.any((t) => t != AskKind.tv)) {
        final more = [
          for (final t in await run(current))
            if (seen.add('${t.type}:${t.id}')) t,
        ];
        if (more.isNotEmpty) relaxed.add(step.label);
        extras.addAll(more);
      }
      step = current.relaxStep();
    }
    // Best first: titles passing every filter, then the relaxed ones.
    final titles = [...exact, ...extras].take(limit).toList();
    final because = <TitleKey, String>{};
    if (anchor == null) {
      final named = await Future.wait([
        for (final type in types)
          _repo.becauseFor(
            type,
            [
              for (final t in titles)
                if (t.type == type) t.id,
            ],
            genres: {
              for (final group in current.queryFor(type).genreGroups) ...group,
            },
          ),
      ]);
      for (var i = 0; i < types.length; i++) {
        for (final e in named[i].entries) {
          because[(id: e.key, type: types[i])] = e.value;
        }
      }
    }
    return CandidateResult(
      titles: titles,
      relaxed: relaxed,
      likeNotFound: like != null && anchorTitle == null,
      anchor: anchorTitle,
      unknownPerson: unknownPerson,
      exactCount: min(exact.length, limit),
      because: because,
    );
  }

  /// The longest start of [like] naming a catalog title, cut only at a connector
  /// ("Lost in Translation" is not "Lost"); a cut must match the asked kind.
  Future<TitleView?> _anchor(String like, String kind) async {
    final words = like.trim().split(RegExp(r'\s+')).take(_likeWords).toList();
    final cuts = [
      words.length,
      for (var n = words.length - 1; n >= 1; n--)
        if (_connectors.contains(words[n].toLowerCase())) n,
    ];
    final queries = [
      for (final n in cuts)
        TitleMatchQuery(key: '$n', title: words.take(n).join(' ')),
    ];
    final found = await _repo.matchTitles(
      queries,
      preferType: kind == AskKind.any ? null : kind,
      mostVoted: true,
    );
    for (final n in cuts) {
      final title = found['$n'];
      if (title == null) continue;
      if (n < words.length && kind != AskKind.any && title.type != kind) {
        continue;
      }
      return title;
    }
    return null;
  }
}
