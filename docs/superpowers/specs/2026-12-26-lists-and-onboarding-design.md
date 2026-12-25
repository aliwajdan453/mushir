# Lists, reviews and onboarding: design

Approved by the maintainer on 2026-12-26, including the v3 migration and the
`flutter_cache_manager` dependency.

## Intent

A new user should learn what Mushir is, pick titles they like, and then keep
their own lists: what to watch next, what they love, and why they rated a title
the way they did. Posters should feel alive while they load.

## Approaches

- **Marks storage.** Columns on `user_marks` (picked) or separate tables. Every
  list already joins `user_marks`; tables would only add joins.
- **Latest titles.** The bundled catalog (picked) or a live TMDB fetch. A live
  fetch needs an API key in the app and ends the offline-only rule. Newer
  titles need a catalog rebuild.

## Behaviour

- **Intro**, then the picker "Which ones did you like?" with a "New releases"
  section above "Highly rated". Picks are saved as watched, not as favorites.
- **My List** is a third tab: Watchlist and Favorites, for movies and shows,
  latest change first.
- **Watchlist** holds unwatched titles only. Marking a title watched, rating it
  or passing on it removes it. A watched title cannot be added.
- **Favorite** is independent of watched and rating. Passing on a title clears it.
- **Discover** skips watchlisted and favorite titles.
- **Review** is optional, up to 1000 characters, blank means none. It is kept
  when the rating is cleared. The prompt depends on the rating.
- **Posters** shimmer while loading, except with reduced motion. Files not used
  for 7 days are deleted when the cache next runs its cleanup.
- Existing marks survive the upgrade from v1 and v2.

## Non-goals

Network sync, sharing, reviews from other people.

Changed later on 2026-12-26: the maintainer asked for a watchlist button on the
swipe deck, which was a non-goal at first.
