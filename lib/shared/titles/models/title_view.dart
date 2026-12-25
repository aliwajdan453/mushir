import 'package:freezed_annotation/freezed_annotation.dart';

part '../../../generated/shared/titles/models/title_view.freezed.dart';

@freezed
abstract class TitleView with _$TitleView {
  const factory TitleView({
    required int id,
    required String title,
    required String overview,
    required List<int> genreIds,
    required String originalLanguage,
    required String type,
    String? originalTitle,
    String? tagline,
    String? posterPath,
    String? backdropPath,
    String? trailerKey,
    String? releaseDate,
    int? year,
    int? runtime,
    int? seasons,
    int? episodes,
    String? status,
    double? voteAverage,
    @Default(0) int voteCount,
    @Default(<String>[]) List<String> cast,
    @Default(<String>[]) List<String> directors,
    @Default(<String>[]) List<String> keywords,
    @Default(<String>[]) List<String> countries,
    @Default(false) bool watched,
    int? rating,
    @Default(false) bool notInterested,
    @Default(false) bool favorite,
    @Default(false) bool watchlisted,
    String? review,
  }) = _TitleView;
}

/// A title the catalog links to, possibly outside the catalog (no poster).
@freezed
abstract class RelatedTitle with _$RelatedTitle {
  const factory RelatedTitle({
    required int id,
    required String type,
    required String title,
    int? year,
    double? voteAverage,
    String? posterPath,
    @Default(false) bool inCatalog,
    @Default(false) bool watched,
  }) = _RelatedTitle;
}

/// The user's mark on one title; also the undo snapshot.
@freezed
abstract class TitleMark with _$TitleMark {
  const factory TitleMark({
    required int id,
    required String type,
    @Default(false) bool watched,
    int? rating,
    @Default(false) bool notInterested,
    @Default(false) bool favorite,
    @Default(false) bool watchlisted,
    String? review,
  }) = _TitleMark;
}

extension MarkedTitle on TitleView {
  TitleView withMark(TitleMark mark) => copyWith(
    watched: mark.watched,
    rating: mark.rating,
    notInterested: mark.notInterested,
    favorite: mark.favorite,
    watchlisted: mark.watchlisted,
    review: mark.review,
  );
}
