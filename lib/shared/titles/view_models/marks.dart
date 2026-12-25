import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../models/title_view.dart';
import '../providers/title_repository_provider.dart';
import '../repo/title_repository.dart';

part '../../../generated/shared/titles/view_models/marks.g.dart';

/// State is the latest batch of changed marks, so lists patch in place.
@Riverpod(keepAlive: true)
class Marks extends _$Marks {
  @override
  List<TitleMark> build() => const [];

  Future<TitleMark> current(int id, String type) async {
    final repo = await ref.read(titleRepositoryProvider.future);
    return repo.currentMark(id, type);
  }

  Future<void> setWatched(int id, String type, bool value) =>
      _change(id, type, (repo) => repo.setWatched(id, type, value));

  Future<void> setRating(int id, String type, int? rating) =>
      _change(id, type, (repo) => repo.setRating(id, type, rating));

  Future<void> setNotInterested(int id, String type, bool value) =>
      _change(id, type, (repo) => repo.setNotInterested(id, type, value));

  Future<void> setFavorite(int id, String type, bool value) =>
      _change(id, type, (repo) => repo.setFavorite(id, type, value));

  Future<void> setWatchlisted(int id, String type, bool value) =>
      _change(id, type, (repo) => repo.setWatchlisted(id, type, value));

  Future<void> rateAndReview(
    int id,
    String type, {
    required int? rating,
    required String? review,
  }) => _change(
    id,
    type,
    (repo) => repo.rateAndReview(id, type, rating: rating, review: review),
  );

  /// Puts a title back to [previous], for undo.
  Future<void> restore(TitleMark previous) =>
      _change(previous.id, previous.type, (repo) => repo.restore(previous));

  /// Announces marks written elsewhere (onboarding).
  void publish(List<TitleMark> changed) => state = changed;

  Future<void> _change(
    int id,
    String type,
    Future<void> Function(TitleRepository repo) write,
  ) async {
    final repo = await ref.read(titleRepositoryProvider.future);
    await write(repo);
    state = [await repo.currentMark(id, type)];
  }
}
