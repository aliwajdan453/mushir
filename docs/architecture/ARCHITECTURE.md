# Architecture

How Mushir's code is organised.

## Layout

```
lib/
  main.dart       runApp(ProviderScope(child: MoviesApp()))
  app/            composes the app: MoviesApp, AppGate, HomeShell
  core/
    catalog/      first-launch install of the bundled catalog
    database/     drift database and its provider
    design_system/  foundations/ (tokens) and components/
    images/       poster file cache
    router/       go_router, AppNavigator, route paths, overlay helpers
    utils/        small helpers (Debouncer)
  shared/         used by two or more features
    backup/       export and import of marks and AI sessions (JSON file)
    onboarding/   the "onboarding done" state
    titles/       title models, repository, Marks, Browse, shared widgets
  modules/        one folder per feature
    ask_ai/  detail/  discover/  launch/  library/  my_list/  onboarding/
  generated/      build output, git-ignored, never committed
```

## Dependency direction

- `app/` may import anything.
- `core/` imports nothing from `app/`, `shared/` or `modules/`. The one
  exception is `lib/core/router/routes.dart`, which composes screens into the
  router.
- `shared/` imports only `core/` and `shared/`.
- `modules/` import `core/` and `shared/`. A module never imports another
  module. If two features need something, move it to `shared/`.
- Imports inside the package are relative (`prefer_relative_imports`).

Nothing enforces this automatically. Check imports in review.

## Inside a module

Use only the folders you need:

| Folder | Holds |
| --- | --- |
| `models/` | Plain data types, freezed classes |
| `repo/` | Database access for the feature |
| `providers/` | Function providers (`@riverpod` on a function) |
| `view_models/` | Notifier classes (`@riverpod` on a class) |
| `views/` | Screens |
| `widgets/` | UI used only by this module |

Chain: view -> view model -> repository -> database. Details and examples:
[RIVERPOD](RIVERPOD.md).

## View or view model

The view draws and collects input. It owns text controllers, scroll
controllers and local widget state, and it calls a method on a view model. It
does not decide what a result means.

The view model owns the request and its consequences: what to load, what to
write, what to publish to other screens. A view may call `ref.read(appNavigatorProvider)`
for a plain tap such as opening a title.

Example: `DiscoverPage._mark` in `lib/modules/discover/views/discover_page.dart`
calls `Marks.setWatched`, shows a snack on failure and rethrows. `Marks` and
`Deck` decide what the write changes.

## Routing

`lib/core/router/` is the only place that imports go_router or uses
`Navigator`.

- `route_paths.dart`: `AppRoutePaths` holds every path.
- `routes.dart`: `appRouterProvider` builds the `GoRouter`. `/` shows
  `AppGate`; `/title/:type/:id` shows `DetailPage` and redirects to `/` if the
  type is not `movie` or `tv` or the id is not a number.
- `app_navigator.dart`: `AppNavigator.push` wraps the router and needs no
  `BuildContext`.
- `lib/shared/titles/navigation/open_title.dart`: `openTitle(...)` is an
  extension on `AppNavigator`.
- `overlay_navigation.dart`: `context.dismissOverlay(result)` closes a sheet or
  dialog; `context.goBack()` pops a page.

Use `ref.read(appNavigatorProvider).openTitle(...)`. `push` returns a Future
that completes when the page is popped, so do not `await` it unless you want
to wait for that.

`/ask-ai/chat` shows `ChatPage`. The Ask AI tab opens it when a model finishes
loading and the tab is visible. Only `widgets/chat_markdown.dart` imports
`gpt_markdown`.

Ask AI calls: `repo/ask_ai_tools.dart` holds the functions the model may call and
runs them, `view_models/turn_run.dart` streams one reply over its passes, and
`models/search_merge.dart` joins the model's arguments with what
`ask_filters.dart` read from the message. Package types stay inside
`repo/flutter_edge_llm_runtime.dart`.

`AppGate` is not a route per state. It switches between install, error,
onboarding and home from provider state.

## Add a feature

1. Create `lib/modules/<name>/` with only the folders you need.
2. Put shared data or queries in `lib/shared/`, not in another module.
3. Read data through a repository provider. Write single-title marks through
   `Marks`.
4. For a new screen, add a path to `AppRoutePaths` and a `GoRoute` in
   `routes.dart`. Open it with `AppNavigator`.
5. Build UI from `lib/core/design_system/` ([DESIGN-SYSTEM](DESIGN-SYSTEM.md)).
6. Run `bash tool/setup.sh` for codegen ([CODEGEN](CODEGEN.md)).
7. Add tests under `test/modules/<name>/` and override providers with
   `test/support/fakes.dart`.
8. Run `bash tool/verify.sh`.
