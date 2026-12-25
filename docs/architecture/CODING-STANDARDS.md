# Coding standards

## Analyzer

`analysis_options.yaml` includes `package:flutter_lints/flutter.yaml` and adds:

- `strict-casts`, `strict-inference`, `strict-raw-types`.
- Extra lint rules: for example `prefer_relative_imports`,
  `require_trailing_commas`, `prefer_const_constructors`,
  `unawaited_futures`, `avoid_print`, `directives_ordering`.
- The `riverpod_lint` plugin.
- `lib/generated/**`, `android/**`, `ios/**` and `build/**` are excluded.

Rules with no lint (layer boundaries, navigation, one-writer marks) are
checked in review.

## Riverpod and freezed

- Notifiers and function providers use `@riverpod`. See [RIVERPOD](RIVERPOD.md).
- freezed 4 syntax: `@freezed abstract class X with _$X { const factory ... }`.
- Part directives: see [CODEGEN](CODEGEN.md).

## Widgets

- `build` composes the tree. Put callbacks with a body in a named method and
  pass a tear-off or a one-line lambda: `onTap: () => _open(title)`.
- `ref.watch` and `ref.read` stay in `build`.
- A `StatefulWidget` must own state (a controller, a flag, a subscription). If
  it owns none, make it stateless.

## Navigation

Never import go_router or call `Navigator` outside `lib/core/router/`. Use
`ref.read(appNavigatorProvider)`, and `context.dismissOverlay()` or
`context.goBack()`. See [ARCHITECTURE](ARCHITECTURE.md).

## Imports

- Relative imports inside the package.
- `package:material_ui/material_ui.dart`, never `package:flutter/material.dart`.
- `package:cupertino_ui/cupertino_ui.dart` is not used yet. When the iOS look
  is added, import it only in `lib/core/design_system/`.

## Comments

The code is the explanation. A comment is for the one thing the names and the
shape cannot say.

- One line. Needing more means the naming or structure needs work.
- Only for something non-obvious: an ordering constraint, a deliberate
  deviation, a workaround.
- No comment that restates the next line, no preamble above a method, no
  changelog of what the code used to do.
- Lasting guidance belongs in `docs/architecture/`.

## Tests

- Mirror `lib/` under `test/`. Shared fakes live in `test/support/`.
- Widget tests use `testApp` from `test/support/fakes.dart` and call
  `loadFonts` once.
- Query and migration tests use a real SQLite file built by
  `createCatalog` in `test/support/test_catalog.dart`.
- A regression test counts only after you have seen it fail against the bug.
