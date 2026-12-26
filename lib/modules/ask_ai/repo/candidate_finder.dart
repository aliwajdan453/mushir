import 'dart:math';

import '../../../shared/titles/models/title_match.dart';
import '../../../shared/titles/models/title_view.dart';
import '../../../shared/titles/repo/title_repository.dart';
import '../models/ask_ai_prompt.dart';
import '../models/ask_filters.dart';
import '../models/candidate_draw.dart';

const _pool = 120;
const _enough = 15;
const _enoughAnchored = 8;

typedef TitleKey = ({int id, String type});

/// Picks the titles the model may choose from for one suggestion request.
class CandidateFinder {
  const CandidateFinder(this._repo);

  final TitleRepository _repo;

  /// Titles the model may choose from, shuffled; [suggested] are left out.
  /// With a known "like X" title: its related titles and theirs, all of them,
  /// at most 30. Otherwise up to 50 drawn from the taste-ranked pool. Filters
  /// are relaxed, softest first, while too few titles pass.
  Future<List<TitleView>> find({
    required String kind,
    required AskFilters filters,
    required Set<TitleKey> suggested,
    required int seed,
  }) async {
    final anchor = await _anchor(filters.like, kind);
    final types = anchor != null
        ? [anchor.type]
        : kind == AskKind.any
        ? const [AskKind.movie, AskKind.tv]
        : [kind];
    final enough = anchor != null ? _enoughAnchored : _enough;
    var current = filters;
    List<TitleView> ranked;
    while (true) {
      final lists = await Future.wait([
        for (final type in types)
          _repo.suggestionCandidates(
            current.queryFor(
              type,
              exclude: {
                for (final s in suggested)
                  if (s.type == type) s.id,
              },
              relatedTo: anchor,
            ),
          ),
      ]);
      ranked = interleave(lists);
      final next = current.relaxed();
      if (ranked.length >= enough || next == null) break;
      current = next;
    }
    if (anchor != null) return ranked..shuffle(Random(seed));
    return drawCandidates(ranked.take(_pool).toList(), seed: seed);
  }

  Future<TitleKey?> _anchor(String? like, String kind) async {
    if (like == null) return null;
    final found = await _repo.matchTitles([
      TitleMatchQuery(key: 'like', title: like),
    ], preferType: kind == AskKind.any ? null : kind);
    final title = found['like'];
    return title == null ? null : (id: title.id, type: title.type);
  }
}
