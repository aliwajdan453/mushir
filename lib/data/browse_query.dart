import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:movies_app/data/title_view.dart';

part '../generated/data/browse_query.freezed.dart';

enum BrowseSort { popular, topRated, newest }

enum LibraryFilter { all, watched, rated, notInterested }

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

@freezed
abstract class CatalogInstallState with _$CatalogInstallState {
  const factory CatalogInstallState({
    required double progress,
    required bool ready,
  }) = _CatalogInstallState;
}
