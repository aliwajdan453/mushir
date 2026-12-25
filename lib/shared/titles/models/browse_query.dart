import 'package:freezed_annotation/freezed_annotation.dart';

import 'title_view.dart';

part '../../../generated/shared/titles/models/browse_query.freezed.dart';

enum BrowseSort { popular, topRated, newest, recentlyMarked }

enum LibraryFilter { all, watched, rated, notInterested, watchlist, favorites }

@freezed
abstract class BrowseQuery with _$BrowseQuery {
  const factory BrowseQuery({
    required String type,
    @Default(LibraryFilter.all) LibraryFilter filter,
    int? genreId,
    @Default(BrowseSort.popular) BrowseSort sort,
    @Default('') String query,
  }) = _BrowseQuery;
}

@freezed
abstract class BrowsePage with _$BrowsePage {
  const factory BrowsePage({
    required List<TitleView> titles,
    required bool hasMore,
  }) = _BrowsePage;
}
