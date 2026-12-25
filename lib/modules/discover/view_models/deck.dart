import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../shared/titles/models/title_view.dart';
import '../../../shared/titles/providers/title_repository_provider.dart';
import '../../../shared/titles/view_models/marks.dart';

part '../../../generated/modules/discover/view_models/deck.g.dart';

const _target = 30;
const _refillBelow = 15;

/// Refills only append, so the card the user is looking at never moves.
@riverpod
class Deck extends _$Deck {
  final _gone = <int>{}; // removed this session; never offered again
  final _recent = <int, TitleView>{}; // for undo
  var _filling = false;

  @override
  Future<List<TitleView>> build(String type) async {
    _gone.clear();
    _recent.clear();
    _filling = false;
    ref.listen(marksProvider, (_, batch) => _onMarks(batch));
    return _fetch(const [], _target);
  }

  void remove(int id) {
    final current = state.value;
    if (current == null) return;
    final card = current.where((t) => t.id == id).firstOrNull;
    if (card == null) return;
    _gone.add(id);
    _recent[id] = card;
    state = AsyncData([...current.where((t) => t.id != id)]);
    _refill();
  }

  void _onMarks(List<TitleMark> batch) {
    for (final mark in batch.where((m) => m.type == type)) {
      final current = state.value;
      if (current == null) return;
      if (mark.watched ||
          mark.notInterested ||
          mark.watchlisted ||
          mark.favorite) {
        remove(mark.id);
      } else if (_gone.remove(mark.id)) {
        // Undo: the card comes back on top.
        final card = _recent.remove(mark.id);
        if (card != null && !current.any((t) => t.id == mark.id)) {
          state = AsyncData([
            card.copyWith(
              watched: mark.watched,
              rating: mark.rating,
              notInterested: mark.notInterested,
              favorite: mark.favorite,
              watchlisted: mark.watchlisted,
              review: mark.review,
            ),
            ...current,
          ]);
        }
      }
    }
  }

  Future<void> _refill() async {
    final current = state.value;
    if (_filling || current == null || current.length >= _refillBelow) return;
    _filling = true;
    try {
      final extra = (await _fetch(
        current,
        _target - current.length,
      )).skip(current.length);
      if (!ref.mounted) return;
      // Marks may have removed cards while fetching; append what is still new.
      final now = state.value ?? current;
      final have = {for (final t in now) t.id};
      state = AsyncData([...now, ...extra.where((t) => have.add(t.id))]);
    } catch (_) {
      // The deck keeps what it has; the next removal tries again.
    } finally {
      _filling = false;
    }
  }

  /// [existing] plus up to [count] new cards: related first, then popular.
  Future<List<TitleView>> _fetch(List<TitleView> existing, int count) async {
    final repo = await ref.read(titleRepositoryProvider.future);
    final skip = {..._gone, for (final t in existing) t.id};
    final related = await repo.candidatesFor(
      type: type,
      limit: count,
      exclude: skip,
    );
    final popular = related.length >= count
        ? const <TitleView>[]
        : await repo.popularUnseen(
            type: type,
            limit: count - related.length,
            exclude: {...skip, for (final t in related) t.id},
          );
    return [...existing, ...related, ...popular];
  }
}
