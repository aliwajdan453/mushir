# Design system

Mushir's design system is in `lib/core/design_system/`. It is built
on `material_ui`, with the Plus Jakarta Sans font.

```
foundations/   tokens and the theme
components/    stateless building blocks
```

## Tokens

All in `foundations/`. Read the file for the values; this page does not copy
them.

- `app_colors.dart`: `AppColors`
- `app_text.dart`: `AppText` (the type scale)
- `app_space.dart`: `AppSpace` (4 pt grid, `minTarget`) and `AppRadius`
- `app_motion.dart`: `AppMotion` (durations, curve)
- `app_theme.dart`: `buildAppTheme()`, which maps the tokens onto `ThemeData`

Rules:

- Use tokens for every colour, text style, space, radius and duration. Do not
  write a hex colour or a magic number in a view.
- If no token fits, stop and ask the maintainer. Do not pick the nearest wrong
  one, and do not add a token without being asked.
- Text pairs must keep WCAG AA contrast (4.5:1 for text, 3:1 for large text
  and UI marks). Secondary text colour is chosen for this.

## Components

Read `components/` for what exists. Reuse before you build. If the same UI
appears in two places, point out the duplication before you write it twice.

- Components are stateless in the sense that they hold no app state and never
  use Riverpod. They get values and callbacks from the caller. A component may
  keep UI-only state, as `Pressable` keeps its pressed flag.
- A component used by one feature stays in that module's `widgets/`. A widget
  used by two features goes in `lib/shared/<area>/widgets/`.

## Motion and accessibility

- Durations come from `AppMotion`. Wrap every duration in
  `AppMotion.of(context, duration)`, which returns zero when the system asks
  for reduced motion. Code that animates without `AppMotion.of` checks
  `MediaQuery.disableAnimationsOf(context)` itself, as `PosterHero` and
  `SwipeDeck` do.
- Tap targets are at least 44 pt (`AppSpace.minTarget`).
- Anything tappable needs a semantic label (`Pressable` requires one).

## Imports

```dart
import 'package:material_ui/material_ui.dart';
```

Never import `package:flutter/material.dart`. The `material_ui` package is the
Material library that ships separately from the Flutter SDK.

`cupertino_ui` is a dependency for the planned native iOS look. No screen uses
it yet. When it is used, keep the import inside `lib/core/design_system/` so
views stay platform-neutral.

## Navigation motion

Keep the platform's page transition. Do not replace route animations with
custom fades or slides. There are two approved exceptions:

- `AppGate`'s fade between install, onboarding and home, which is a launch
  hand-off and not a navigation.
- The title detail route, built by `PosterPage` (`components/poster_page.dart`).
  It fades in (`AppMotion.page`) and out (`AppMotion.medium`) and does not
  slide. The page below does not move: the route is not a Material or
  Cupertino route mixin. On iOS the edge swipe drags the page with the finger
  and does not fade. The poster hero flies on a straight path, except during a
  swipe and once the detail poster has scrolled out of view.

## Images

Posters load through `cached_network_image` from `image.tmdb.org`, with
`Shimmer` as the placeholder. Pass `posterCache` (`lib/core/images/`) to every
image; it deletes files not used for 7 days. Sizes come
from `PosterSize` in `lib/shared/titles/models/title_format.dart`. Shared
poster widgets are in `lib/shared/titles/widgets/`.
