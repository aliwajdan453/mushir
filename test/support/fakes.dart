import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:movies_app/core/catalog/catalog_install_provider.dart';
import 'package:movies_app/core/catalog/catalog_install_state.dart';
import 'package:movies_app/core/design_system/foundations/app_theme.dart';
import 'package:movies_app/core/router/route_paths.dart';
import 'package:movies_app/core/router/routes.dart';
import 'package:movies_app/modules/detail/providers/title_detail_providers.dart';
import 'package:movies_app/modules/discover/view_models/deck.dart';
import 'package:movies_app/modules/onboarding/providers/onboarding_picks_provider.dart';
import 'package:movies_app/shared/onboarding/view_models/onboarding.dart';
import 'package:movies_app/shared/titles/models/browse_query.dart';
import 'package:movies_app/shared/titles/models/title_view.dart';
import 'package:movies_app/shared/titles/view_models/browse.dart';
import 'package:movies_app/shared/titles/view_models/marks.dart';

TitleView fakeTitle(
  int id, {
  String type = 'movie',
  String? name,
  bool watched = false,
  bool notInterested = false,
  bool favorite = false,
  bool watchlisted = false,
  String? review,
  int? rating,
  String overview = 'A short overview.',
}) => TitleView(
  id: id,
  type: type,
  title: name ?? 'Title $id',
  overview: overview,
  genreIds: const [18],
  originalLanguage: 'en',
  releaseDate: '2021-05-01',
  year: 2021,
  voteAverage: 8.1,
  voteCount: 1200,
  watched: watched,
  notInterested: notInterested,
  favorite: favorite,
  watchlisted: watchlisted,
  review: review,
  rating: rating,
);

TitleView bareTitle() => const TitleView(
  id: 7,
  type: 'movie',
  title: 'Bare',
  overview: '',
  genreIds: [],
  originalLanguage: '',
);

class FakeMarks extends Marks {
  FakeMarks({this.failWith});

  /// When set, every mark throws it.
  final Object? failWith;
  final log = <String>[];
  final restored = <TitleMark>[];

  @override
  List<TitleMark> build() => const [];

  @override
  Future<TitleMark> current(int id, String type) async =>
      TitleMark(id: id, type: type, rating: 3);

  @override
  Future<void> setWatched(int id, String type, bool value) async =>
      failWith != null ? throw failWith! : log.add('watched:$type:$id:$value');

  @override
  Future<void> setRating(int id, String type, int? rating) async =>
      log.add('rating:$type:$id:$rating');

  @override
  Future<void> setNotInterested(int id, String type, bool value) async =>
      log.add('pass:$type:$id:$value');

  @override
  Future<void> setFavorite(int id, String type, bool value) async =>
      log.add('favorite:$type:$id:$value');

  @override
  Future<void> setWatchlisted(int id, String type, bool value) async =>
      failWith != null
      ? throw failWith!
      : log.add('watchlist:$type:$id:$value');

  @override
  Future<void> rateAndReview(
    int id,
    String type, {
    required int? rating,
    required String? review,
  }) async => log.add('review:$type:$id:$rating:$review');

  @override
  Future<void> restore(TitleMark previous) async => restored.add(previous);
}

class FakeOnboarding extends Onboarding {
  FakeOnboarding({this.done = false});

  final bool done;
  static Set<({int id, String type})>? completedWith;
  static bool failNext = false;

  @override
  Future<bool> build() async => done;

  @override
  Future<void> complete(Set<({int id, String type})> picks) async {
    if (failNext) {
      failNext = false;
      throw StateError('disk full');
    }
    completedWith = picks;
    state = const AsyncData(true);
  }

  @override
  Future<void> skip() async => state = const AsyncData(true);

  @override
  Future<void> reset() async => state = const AsyncData(false);
}

class FakeBrowse extends Browse {
  FakeBrowse(this.pages, {this.onLoadMore});

  final FutureOr<BrowsePage> Function(BrowseQuery query) pages;
  final void Function()? onLoadMore;

  @override
  Future<BrowsePage> build(BrowseQuery query) async => pages(query);

  @override
  Future<void> loadMore() async => onLoadMore?.call();
}

class FakeDeck extends Deck {
  FakeDeck(this.titles);

  final List<TitleView> titles;

  @override
  Future<List<TitleView>> build(String type) async => titles;

  @override
  void remove(int id) {}
}

BrowsePage page(List<TitleView> titles) =>
    BrowsePage(titles: titles, hasMore: false);

Future<void> loadFonts() async {
  final loader = FontLoader('PlusJakartaSans');
  for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
    loader.addFont(rootBundle.load('assets/fonts/PlusJakartaSans-$weight.ttf'));
  }
  await loader.load();
}

Widget testApp({
  Widget? home,
  Override? install,
  Override? titleById,
  Override? related,
  bool onboarded = true,
  List<TitleView>? deck,
  FutureOr<BrowsePage> Function(BrowseQuery)? browse,
  Map<String, List<TitleView>>? picks,
  Map<String, List<TitleView>>? recent,
  FakeMarks? marks,
  void Function()? onLoadMore,
}) {
  final overrides = <Override>[
    install ??
        catalogInstallProvider.overrideWith(
          (ref) =>
              Stream.value(const CatalogInstallState(progress: 1, ready: true)),
        ),
    onboardingProvider.overrideWith(() => FakeOnboarding(done: onboarded)),
    marksProvider.overrideWith(() => marks ?? FakeMarks()),
    deckProvider.overrideWith2(
      (type) => FakeDeck(deck ?? [fakeTitle(1), fakeTitle(2), fakeTitle(3)]),
    ),
    browseProvider.overrideWith2(
      (query) => FakeBrowse(
        browse ?? (_) => page([fakeTitle(1)]),
        onLoadMore: onLoadMore,
      ),
    ),
    onboardingPicksProvider.overrideWith(
      (ref, type) => (picks ?? const {})[type] ?? <TitleView>[],
    ),
    recentReleasesProvider.overrideWith(
      (ref, type) => (recent ?? const {})[type] ?? <TitleView>[],
    ),
    titleById ??
        titleByIdProvider.overrideWith(
          (ref, arg) => fakeTitle(arg.$1, type: arg.$2),
        ),
    related ??
        relatedTitlesProvider.overrideWith((ref, arg) => <RelatedTitle>[]),
  ];
  if (home != null) {
    overrides.add(
      appRouterProvider.overrideWith((ref) {
        final router = GoRouter(
          routes: [
            GoRoute(
              path: AppRoutePaths.home,
              builder: (context, state) => home,
            ),
            titleRoute(),
          ],
        );
        ref.onDispose(router.dispose);
        return router;
      }),
    );
  }
  return ProviderScope(
    overrides: overrides,
    child: Consumer(
      builder: (context, ref, _) => MaterialApp.router(
        routerConfig: ref.watch(appRouterProvider),
        theme: buildAppTheme(),
        debugShowCheckedModeBanner: false,
        builder: (context, child) => MediaQuery.withClampedTextScaling(
          minScaleFactor: 1,
          maxScaleFactor: 2,
          child: child!,
        ),
      ),
    ),
  );
}

void useSurface(
  WidgetTester tester, {
  Size size = const Size(375, 667),
  double textScale = 1,
}) {
  tester.view.physicalSize = size * 2;
  tester.view.devicePixelRatio = 2;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(() {
    tester.view.reset();
    tester.platformDispatcher.clearAllTestValues();
  });
}
