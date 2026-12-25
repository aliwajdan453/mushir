import 'package:movies_app/data/title_repository.dart';
import 'package:movies_app/data/title_view.dart';
import 'package:movies_app/providers/app_providers.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part '../generated/providers/marks.g.dart';

/// The state is the latest batch of changed marks (a fresh list each time), so
/// open lists can patch themselves in place instead of reloading.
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
