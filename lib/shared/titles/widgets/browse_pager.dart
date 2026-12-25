import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../models/browse_query.dart';
import '../view_models/browse.dart';

const _loadMoreExtent = 900.0;

/// Scrolls to the top on a new query and loads more near the end.
mixin BrowsePager<T extends ConsumerStatefulWidget> on ConsumerState<T> {
  // Owned by the shell, so the tab bar and status bar can scroll it.
  ScrollController? _scroll;
  bool _loadingMore = false;
  bool _checkQueued = false;

  BrowseQuery get query;

  ScrollController? get scroll => _scroll;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final next = PrimaryScrollController.of(context);
    if (next == _scroll) return;
    _scroll?.removeListener(_maybeLoadMore);
    _scroll = next..addListener(_maybeLoadMore);
  }

  @override
  void dispose() {
    _scroll?.removeListener(_maybeLoadMore);
    super.dispose();
  }

  void changeQuery(VoidCallback change) {
    setState(change);
    _showTop();
    _scheduleLoadCheck();
  }

  void onPage(AsyncValue<BrowsePage>? previous, AsyncValue<BrowsePage> next) {
    if (next.hasValue) _scheduleLoadCheck();
  }

  // The controls are pinned, so new results may arrive while scrolled down.
  void _showTop() {
    final scroll = _scroll;
    if (scroll != null && scroll.hasClients && scroll.offset > 0) {
      scroll.jumpTo(0);
    }
  }

  // A page shorter than the viewport never scrolls, so check after layout.
  void _scheduleLoadCheck() {
    if (_checkQueued) return;
    _checkQueued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkQueued = false;
      if (mounted) _maybeLoadMore();
    });
  }

  void _maybeLoadMore() {
    final scroll = _scroll;
    if (_loadingMore || scroll == null || !scroll.hasClients) return;
    final pages = browseProvider(query);
    // A jump to the top runs this before the page watches the new query.
    if (!ref.read(pages.exists)) return;
    if (!(ref.read(pages).value?.hasMore ?? false)) return;
    if (scroll.position.extentAfter > _loadMoreExtent) return;
    _loadingMore = true;
    ref
        .read(pages.notifier)
        .loadMore()
        // The rows stay on screen; the next scroll tries again.
        .catchError((Object _) {})
        .whenComplete(() => _loadingMore = false);
  }
}
