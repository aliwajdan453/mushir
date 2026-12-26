# Design system

Mushir's design system is in `lib/core/design_system/`. It is built
on `material_ui` (Android, Material 3 Expressive) and `cupertino_ui` (iOS),
with the Plus Jakarta Sans font. Light theme only.

```
foundations/   tokens, springs, icons, the theme and PlatformWidget
components/    building blocks that pick their platform layout
```

## Tokens

All in `foundations/`. Read the file for the values; this page does not copy
them.

- `app_colors.dart`: `AppColors`
- `app_text.dart`: `AppText` (the type scale)
- `app_space.dart`: `AppSpace` (4 pt grid, `minTarget`) and `AppRadius`
- `app_motion.dart`: `AppMotion` (durations, curves)
- `app_springs.dart`: `AppSprings` (springs by response and damping, momentum
  projection, rubber band)
- `app_icons.dart`: `AppIcons`, each icon with its Cupertino and Material glyph
- `app_theme.dart`: `buildAppTheme()`, which maps the tokens onto `ThemeData`

Rules:

- Use tokens for every colour, text style, space, radius and duration. Do not
  write a hex colour or a magic number in a view.
- If no token fits, stop and ask the maintainer. Do not pick the nearest wrong
  one, and do not add a token without being asked.
- Text pairs must keep WCAG AA contrast (4.5:1 for text, 3:1 for large text
  and UI marks). Secondary text colour is chosen for this.

## Platform layout

A view calls one widget; that widget decides how it looks on each platform.

- A component that differs by platform extends `PlatformWidget` and implements
  `buildCupertino` and `buildMaterial`. A function uses `context.isCupertino`.
- Views, modules and `lib/shared/` contain no platform checks.
- The platform comes from the theme. Test both with `TargetPlatformVariant`.
- A blur goes on bars only, on iOS only, never inside a list.

| Need | Use |
| --- | --- |
| Scrolling page with a collapsing title | `AppSliverPage` |
| Bar on a page that does not scroll | `AppTopBar` |
| Bar over artwork, its round buttons | `AppOverlayBar`, `AppCircleButton` |
| Tabs, bottom surface | `AppTabBar`, `AppBottomBar` |
| Short message, confirmation | `showAppMessage`, `showAppConfirm` |
| Sheet, choices in a sheet | `showAppSheet`, `AppChoiceSection` |
| Pull-down menu | `AppMenuButton` |
| One-line and multi-line text input | `SearchField`, `AppTextArea` |
| Buttons, busy state | `PrimaryButton`, `AppTextButton`, `AppSpinner` |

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
- Anything the user can touch moves with a spring from `AppSprings`. Start from
  the current value and pass on the release velocity.
- Per-frame motion changes only transforms and opacity. Drive it with a
  listenable and a prebuilt child, never with `setState`.
- Do not use `Opacity` in a list. `PosterImage` has an `opacity` for that.
- Tap targets are at least 44 pt (`AppSpace.minTarget`).
- Anything tappable needs a semantic label (`Pressable` requires one).

## Imports

```dart
import 'package:material_ui/material_ui.dart';
```

Never import `package:flutter/material.dart`. The `material_ui` package is the
Material library that ships separately from the Flutter SDK.

Import `cupertino_ui` only inside `lib/core/design_system/`, so views stay
platform-neutral.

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
