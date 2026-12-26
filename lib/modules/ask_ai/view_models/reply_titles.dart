import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../shared/titles/models/title_match.dart';
import '../../../shared/titles/models/title_view.dart';
import '../../../shared/titles/providers/title_repository_provider.dart';
import '../../../shared/titles/view_models/marks.dart';
import '../models/candidate_match.dart';
import '../models/reply_parts.dart';
import '../models/title_ref.dart';

part '../../../generated/modules/ask_ai/view_models/reply_titles.g.dart';

/// Catalog titles found for lines of replies. A key with a null value was
/// looked up and is not in the library; a missing key was not looked up yet.
@riverpod
class ReplyTitles extends _$ReplyTitles {
  final _asking = <String>{};

  @override
  Map<String, TitleView?> build() {
    ref.listen(marksProvider, (_, batch) => _patch(batch));
    return const {};
  }

  /// The cache key of [title] in a turn of [kind] that was offered [offered].
  static String keyOf(ReplyTitle title, String kind, List<TitleRef> offered) =>
      '$kind|${Object.hashAll(offered.map((c) => c.id))}|${title.key}';

  /// One query for every title of [titles] that is neither known nor asked.
  Future<void> resolve(
    Iterable<ReplyTitle> titles,
    String kind,
    List<TitleRef> offered,
  ) async {
    final fresh = <String, ReplyTitle>{};
    for (final title in titles) {
      final key = keyOf(title, kind, offered);
      if (!state.containsKey(key) && !_asking.contains(key)) {
        fresh[key] = title;
      }
    }
    if (fresh.isEmpty) return;
    _asking.addAll(fresh.keys);
    try {
      final repo = await ref.read(titleRepositoryProvider.future);
      final chosen = {
        for (final e in fresh.entries) e.key: mapToCandidate(e.value, offered),
      };
      final byRef = await repo.findMany([
        for (final c in chosen.values)
          if (c != null) (id: c.id, type: c.type),
      ]);
      final byKey = {for (final t in byRef) (t.id, t.type): t};
      final found = <String, TitleView>{
        for (final e in chosen.entries)
          if (e.value case final c?) e.key: ?byKey[(c.id, c.type)],
      };
      final unmapped = {
        for (final e in fresh.entries)
          if (!found.containsKey(e.key)) e.key: e.value,
      };
      if (unmapped.isNotEmpty) {
        found.addAll(
          await repo.matchTitles([
            for (final e in unmapped.entries)
              TitleMatchQuery(
                key: e.key,
                title: e.value.title,
                year: e.value.year,
              ),
          ], preferType: kind == 'any' ? null : kind),
        );
      }
      if (!ref.mounted) return;
      state = {...state, for (final key in fresh.keys) key: found[key]};
    } catch (error) {
      // Lines stay plain text when the library cannot be read.
      debugPrint('Ask AI could not look up titles: $error');
    } finally {
      _asking.removeAll(fresh.keys);
    }
  }

  void _patch(List<TitleMark> batch) {
    if (batch.isEmpty || state.isEmpty) return;
    final marks = {for (final m in batch) (m.id, m.type): m};
    Map<String, TitleView?>? next;
    for (final entry in state.entries) {
      final title = entry.value;
      if (title == null) continue;
      final mark = marks[(title.id, title.type)];
      if (mark == null) continue;
      (next ??= Map.of(state))[entry.key] = title.withMark(mark);
    }
    if (next != null) state = next;
  }
}
