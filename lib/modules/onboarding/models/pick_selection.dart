import 'package:flutter/foundation.dart';

import '../../../shared/titles/models/title_view.dart';

typedef TitleKey = ({int id, String type});

TitleKey keyOf(TitleView t) => (id: t.id, type: t.type);

/// Picks in the order they were made. The same id can be a movie and a show.
class PickSelection extends ChangeNotifier {
  final Map<TitleKey, TitleView> _picked = {};

  int get count => _picked.length;
  bool contains(TitleKey key) => _picked.containsKey(key);
  Set<TitleKey> get keys => _picked.keys.toSet();

  /// Latest picks first.
  List<TitleView> recent(int n) =>
      _picked.values.toList().reversed.take(n).toList();

  void toggle(TitleView title) {
    final key = keyOf(title);
    if (_picked.remove(key) == null) _picked[key] = title;
    notifyListeners();
  }
}
