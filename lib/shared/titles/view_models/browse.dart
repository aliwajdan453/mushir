import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../models/browse_query.dart';
import '../models/title_view.dart';
import '../providers/title_repository_provider.dart';
import 'marks.dart';

part '../../../generated/shared/titles/view_models/browse.g.dart';

const _pageSize = 60;

@riverpod
class Browse extends _$Browse {
  var _offset = 0; // rows consumed from the database, not list length
  var _loading = false;

  @override
  Future<BrowsePage> build(BrowseQuery query) async {
    _offset = 0;
    _loading = false;
    ref.listen(marksProvider, (_, batch) => _patch(batch));
    final repo = await ref.watch(titleRepositoryProvider.future);
    final rows = await repo.browse(query, limit: _pageSize + 1);
    return _page(rows, const []);
  }

  Future<void> loadMore() async {
    final current = state.value;
    if (_loading || current == null || !current.hasMore) return;
    _loading = true;
    try {
      final repo = await ref.read(titleRepositoryProvider.future);
      final rows = await repo.browse(
        query,
        limit: _pageSize + 1,
        offset: _offset,
      );
      // State may have been replaced (query change) while waiting.
      if (!ref.mounted) return;
      state = AsyncData(_page(rows, state.value?.titles ?? current.titles));
    } catch (_) {
      // Keep what is shown; the next scroll retries.
    } finally {
      _loading = false;
    }
  }

  BrowsePage _page(List<TitleView> rows, List<TitleView> existing) {
    final hasMore = rows.length > _pageSize;
    final fresh = hasMore ? rows.sublist(0, _pageSize) : rows;
    _offset += fresh.length;
    final known = {for (final t in existing) t.id};
    return BrowsePage(
      titles: [...existing, ...fresh.where((t) => known.add(t.id))],
      hasMore: hasMore,
    );
  }

  void _patch(List<TitleMark> batch) {
    final page = state.value;
    if (page == null) return;
    var titles = page.titles;
    var needsReload = false;
    for (final mark in batch.where((m) => m.type == query.type)) {
      final index = titles.indexWhere((t) => t.id == mark.id);
      final fits = _fits(mark);
      if (index < 0) {
        needsReload |= fits && query.filter != LibraryFilter.all;
      } else if (!fits) {
        titles = [...titles]..removeAt(index);
        _offset--; // the database result shrank by one as well
      } else {
        titles = [...titles]
          ..[index] = titles[index].copyWith(
            watched: mark.watched,
            rating: mark.rating,
            notInterested: mark.notInterested,
            favorite: mark.favorite,
            watchlisted: mark.watchlisted,
            review: mark.review,
          );
      }
    }
    if (needsReload) {
      ref.invalidateSelf(asReload: true);
    } else {
      state = AsyncData(BrowsePage(titles: titles, hasMore: page.hasMore));
    }
  }

  bool _fits(TitleMark mark) => switch (query.filter) {
    LibraryFilter.all => true,
    LibraryFilter.watched => mark.watched,
    LibraryFilter.rated => mark.rating != null,
    LibraryFilter.notInterested => mark.notInterested,
    LibraryFilter.watchlist => mark.watchlisted,
    LibraryFilter.favorites => mark.favorite,
  };
}
