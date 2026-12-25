import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/titles/models/title_view.dart';
import 'pick_selection.dart';

/// The titles shown by the picker: new releases, then the rest without repeats.
class PickLists {
  const PickLists(this.recent, this.rest);

  final List<TitleView> recent;
  final List<TitleView> rest;

  bool get isEmpty => recent.isEmpty && rest.isEmpty;
}

/// What the picker can show now: lists once settled, or a failure.
class PickResult {
  const PickResult({this.lists, this.failed = false});

  /// Search results go in one list, without a heading.
  factory PickResult.search(List<TitleView>? found, {required bool failed}) =>
      PickResult(
        lists: found == null ? null : PickLists(const [], found),
        failed: failed,
      );

  /// Waits until both lists settle, so the grid never shifts.
  factory PickResult.browse(
    AsyncValue<List<TitleView>> picks,
    AsyncValue<List<TitleView>> recent,
  ) {
    final settled =
        (picks.hasValue || picks.hasError) &&
        (recent.hasValue || recent.hasError);
    if (!settled) return const PickResult();
    final fresh = recent.value ?? const <TitleView>[];
    if (picks.hasError && fresh.isEmpty) return const PickResult(failed: true);
    final seen = {for (final t in fresh) keyOf(t)};
    final rest = [
      for (final t in picks.value ?? const <TitleView>[])
        if (!seen.contains(keyOf(t))) t,
    ];
    return PickResult(lists: PickLists(fresh, rest));
  }

  final PickLists? lists;
  final bool failed;
}
