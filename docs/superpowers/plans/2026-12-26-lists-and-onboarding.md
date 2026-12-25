# Lists, reviews and onboarding: implementation plan

**Goal:** Add an intro, a watchlist, favorites, reviews, and shimmering posters with a 7-day cache.
**Architecture:** Three columns on `user_marks`, written through `Marks`. Lists are `Browse` queries with new filters. UI reuses the design system.
**Spec:** `docs/superpowers/specs/2026-12-26-lists-and-onboarding-design.md`

## Global constraints

- AGENTS.md and RULES.md apply: tokens only, `material_ui`, no module-to-module imports, one-line comments, no git writes by builders.
- UI spelling: "Favorites", "Watchlist", "My List".
- Text must fit at scale 2.0 on 375x667. Tap targets are at least 44 pt.
- Test first: write the listed tests, see them fail, then implement.
- Task 1 runs alone. Tasks 2 to 5 run in parallel, touch only their own files and add no codegen.

## Review focus

1. A v1 or v2 database with marks opens with every mark intact (Task 1).
2. Undo after passing on a watchlisted favorite restores both and the review (Task 1).
3. A blank review is stored as null; quotes and emoji survive (Task 1).
4. The keyboard does not cover the review box or Save on a small phone (Task 5).
5. Removing the last watchlist title from its detail page leaves the empty state (Task 4).

## Task 1: Data layer

**Files:** `lib/core/database/app_database.dart`; `lib/shared/titles/models/{title_view,browse_query}.dart`; `lib/shared/titles/repo/title_repository.dart`; `lib/shared/titles/view_models/{marks,browse}.dart`; `lib/modules/discover/view_models/deck.dart`; `lib/modules/onboarding/providers/onboarding_picks_provider.dart`; `test/support/fakes.dart`; `test/core/database/migration_test.dart`; `test/shared/titles/providers_test.dart`.

**Produces:**
- `UserMarks`: `favorite` and `watchlisted` (bool, default false), `review` (text, nullable). `schemaVersion` 3; `if (from < 3)` adds the three columns.
- `TitleView` and `TitleMark`: `@Default(false) bool favorite`, `@Default(false) bool watchlisted`, `String? review`.
- `LibraryFilter.watchlist`, `LibraryFilter.favorites`; `BrowseSort.recentlyMarked` (`m.updated_at DESC, t.rowid`; with filter `all` it falls back to popular).
- `Marks.setFavorite(int id, String type, bool value)`, `Marks.setWatchlisted(int id, String type, bool value)`, `Marks.rateAndReview(int id, String type, {required int? rating, required String? review})`, each with a repository method of the same name.
- `TitleRepository.recentReleases(String type, {int limit = 18, DateTime? now})`: poster present, released on or before `now`, year at least `now.year - 1`, by popularity. Provider `recentReleases(type)` beside `onboardingPicks`.
- Fakes: `FakeMarks` logs `favorite:$type:$id:$value`, `watchlist:$type:$id:$value`, `review:$type:$id:$rating:$review`. `testApp(recent: Map<String, List<TitleView>>?)` overrides `recentReleasesProvider`, default empty. `fakeTitle` takes `favorite`, `watchlisted`, `review`.

**Write rules (absent columns keep their value):**

| Action | Also sets |
| --- | --- |
| watched true, any rating, onboarding picks | watchlisted false |
| not interested true | favorite false, watchlisted false; review kept |
| watchlisted true | not interested false; no write at all if the title is watched |
| favorite true | not interested false |
| rateAndReview, rating set | same as setRating, in one write |
| rateAndReview, rating null | rating null, review written, watched unchanged |
| restore | every field |

Review is trimmed; blank becomes null. Rating outside 1 to 5 is ignored.
`_unmarked` also excludes watchlisted and favorite. `Browse._patch`/`_fits` and `Deck._onMarks` handle the new fields.

**Tests:** one per row of the table; v1 and v2 migrations keep marks and get the defaults; both filters list and patch live; deck drops a watchlisted card and restores it when removed; `recentReleases` honours `now`, year and poster; review with quotes and emoji round-trips.

## Task 2: Shimmer and poster cache

**Files:** create `lib/core/design_system/components/shimmer.dart`, `lib/core/images/poster_cache.dart`, `test/core/design_system/shimmer_test.dart`, `test/shared/titles/poster_image_test.dart`; modify `lib/core/design_system/foundations/app_motion.dart`, `lib/shared/titles/widgets/{poster_image,poster_grid}.dart`, `pubspec.yaml`, `pubspec.lock`.

- `Shimmer({Key? key})`: fills its parent, sweeps `AppColors.canvas` over `AppColors.fill` with period `AppMotion.shimmer` (1200 ms). With `MediaQuery.disableAnimationsOf` it is a still `AppColors.fill` and no ticker runs. Disposes its controller.
- `final posterCache = CacheManager(Config('posters', stalePeriod: const Duration(days: 7), maxNrOfCacheObjects: 1000))`.
- `PosterImage` and `precachePoster` both use `posterCache`. `Shimmer` is the placeholder there and in `PosterGridSkeleton` (keep its rounded clip).
- Add `flutter_cache_manager` with `flutter pub add`.

**Tests:** sweep moves between frames; reduced motion has no transient callbacks; `PosterImage` with a path uses `posterCache` and builds a `Shimmer` placeholder; config is 7 days.

## Task 3: Intro and picker

**Files:** create `lib/modules/onboarding/views/picker_page.dart` (today's `OnboardingPage` body), `lib/modules/onboarding/widgets/intro_view.dart`; modify `lib/modules/onboarding/views/onboarding_page.dart`, `lib/modules/onboarding/widgets/pick_grid.dart`, `test/modules/onboarding/onboarding_test.dart`, and other tests only where they assume the picker is first.

- `OnboardingPage` shows `IntroView(onStart:)`, then the picker. The step is local state.
- Intro copy. Title "Welcome to Mushir"; body "Find your next movie or show from the ones you already like."; rows "Swipe to discover" / "Go through suggestions based on your taste.", "Keep your lists" / "Save what to watch next and mark your favorites.", "Stays on your phone" / "No account. Your picks and ratings never leave this device."; button "Get started", key `onboarding-start`.
- Picker title "Which ones did you like?". Not searching: heading "New releases" with `recentReleasesProvider`, then "Highly rated" with `onboardingPicksProvider`. A title in both shows only under "New releases". An empty or failed recent list hides that heading; the rest still works.

**Tests:** intro first and start opens the picker; both sections shown and duplicates removed; a pick from New releases reaches `complete`; no recent releases hides the heading; intro fits at scale 2.0. Existing tests pass through the intro.

## Task 4: My List tab

**Files:** move `lib/modules/library/widgets/library_grid.dart` to `lib/shared/titles/widgets/title_grid.dart` (`TitleGrid`, new required `String heroPrefix`) and `poster_tile.dart` to the same folder; create `lib/modules/my_list/views/my_list_page.dart`, `test/modules/my_list/my_list_test.dart`; modify `lib/modules/library/views/library_page.dart`, `lib/app/home_shell.dart`, imports in existing tests.

- `MyListPage`: title "My List", `SegmentedTabs` "Watchlist" and "Favorites" (`keyPrefix: 'my-list'`), `FilterPill` "Movies" and "Shows" (keys `my-list-movie`, `my-list-tv`), `TitleGrid` with `heroPrefix: 'mylist'`, sort `recentlyMarked`. Paging, error and skeleton behave as in `LibraryPage`.
- Empty: "Nothing to watch yet" / "Open a title and add it to your watchlist." and "No favorites yet" / "Open a title and mark it as a favorite."
- `HomeShell` third destination "My List", `Icons.bookmarks_outlined` / `Icons.bookmarks_rounded`. Library redo dialog text: "You will pick titles you like again."

**Tests:** tab opens; each segment and pill sends the right `BrowseQuery`; both empty states; tap opens the title; with a real repository, removing the last watchlist title leaves the empty state; fits at scale 2.0.

## Task 5: Detail actions and reviews

**Files:** modify `lib/shared/titles/widgets/rating_sheet.dart`, `lib/modules/detail/widgets/detail_actions.dart`, `lib/modules/discover/views/discover_page.dart`, `test/modules/detail/detail_test.dart`, `test/modules/discover/discover_test.dart`; create `lib/modules/detail/widgets/review_card.dart`, `test/shared/titles/rating_sheet_test.dart`.

- `showRatingSheet(context, {required String title, required int? rating, required String? review})` returns `Future<RatingResult?>`; `typedef RatingResult = ({int? rating, String? review})`. Null means dismissed, nothing saved. Stars change local state only. Once there is a rating or a review, a multi-line box (key `review-field`, max 1000) and "Save" (key `rating-save`) appear.
- Prompt: 1 or 2 "What didn't you like?", 3 or none "What did you think?", 4 or 5 "What did you like?". The label adds "(optional)".
- Both callers save with `Marks.rateAndReview`.
- Detail (changed by the maintainer after review): the top bar has "Watchlist" (key `detail-watchlist`, bookmark outline/filled, disabled when watched) and "Favorite" (key `detail-favorite`, heart outline/filled), exposing selected state to semantics.
- Detail stars still save at once with `setRating`. When a rating or review exists, `ReviewCard` (key `detail-review`) shows the review, or the prompt, and opens the sheet.

**Tests:** rating with and without text; dismissal saves nothing; prompt per rating; clearing the text returns null; Save stays visible above a 300 pt keyboard on 375x667; detail toggles log correctly; watchlist disabled when watched; review card shows text and opens the sheet.

## Task 6: Integration (lead)

`bash tool/verify.sh`; docs; real catalog test; on the Opt simulator: fresh install to home, watchlist, favorite, review, restart, v2 upgrade, newest titles from list to detail, poster files on disk, expiry after ageing the cache.
