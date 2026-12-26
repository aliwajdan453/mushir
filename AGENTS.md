# AGENTS.md

Facts and hard rules for any agent working on Mushir. The workflow is in
[RULES.md](RULES.md).

## Project

Mushir is an offline Flutter app (Android and iPhone only) that suggests movies and TV from
what the user has watched. Riverpod 3 codegen, drift/SQLite, freezed, go_router,
`material_ui`. No backend, accounts or localisation. Network use is poster
images from image.tmdb.org and the model downloads a user starts from Ask AI
(from huggingface.co). The catalog is not in git; the app shows
"Could not set up your library" until one is packed (see
[CATALOG.md](docs/architecture/CATALOG.md)).

## Commands

| Task | Command |
| --- | --- |
| After clone or `pubspec.yaml` change | `bash tool/setup.sh` |
| Watch codegen | `dart run build_runner watch` |
| Analyze | `flutter analyze` |
| Test | `flutter test` |
| Everything before "done" | `bash tool/verify.sh` |
| Build a catalog | `python3 tool/build_catalog.py --input-dir <dumps>` |
| Pack a catalog | `python3 tool/pack_catalog.py path/to/catalog.db` |

## Layout

`lib/app` composes. `lib/core` is infrastructure. `lib/shared` holds what two or
more features use. `lib/modules/<feature>` is one feature. Read the tree with
`find lib -name '*.dart' -not -path '*/generated/*'`.

## Hard rules

- Layers: core imports nothing from app, shared or modules, except
  `lib/core/router/routes.dart`. Shared imports only core and shared. Modules
  never import each other. Details: [ARCHITECTURE](docs/architecture/ARCHITECTURE.md).
- Codegen: generated code lives only in `lib/generated/`, is git-ignored and
  never committed. Part directives are relative to it. See
  [CODEGEN](docs/architecture/CODEGEN.md).
- Navigation: use `ref.read(appNavigatorProvider)`. go_router and `Navigator`
  appear only in `lib/core/router/`. Paths come from `AppRoutePaths`.
- State: single-title marks are written only by `Marks`. Features never call
  each other's notifiers. See [RIVERPOD](docs/architecture/RIVERPOD.md).
- UI: tokens only, import `package:material_ui/material_ui.dart`, never
  `package:flutter/material.dart`. See
  [DESIGN-SYSTEM](docs/architecture/DESIGN-SYSTEM.md).
- No secrets, signing ids, absolute local paths or catalog data in any file.
- Comments: one line, only for what the code cannot say. No essays, no
  changelogs.
- Lints are in `analysis_options.yaml`. Rules that have no lint are checked in
  review.
- No git writes (commit, push, branch, reset) unless the maintainer asks.
- New dependencies, schema or migration changes, and deleting files outside
  your scope need the maintainer's approval first.

## Docs

- [ARCHITECTURE](docs/architecture/ARCHITECTURE.md): layout, layers, routing, adding a feature.
- [RIVERPOD](docs/architecture/RIVERPOD.md): providers, marks coordination, tests.
- [CODEGEN](docs/architecture/CODEGEN.md): build_runner and part paths.
- [CODING-STANDARDS](docs/architecture/CODING-STANDARDS.md): style and lints.
- [ERROR-HANDLING](docs/architecture/ERROR-HANDLING.md): load, retry and failure rules.
- [DESIGN-SYSTEM](docs/architecture/DESIGN-SYSTEM.md): tokens and components.
- [CATALOG](docs/architecture/CATALOG.md): schema, packing, install, data terms.
- [TOOLCHAIN](docs/architecture/TOOLCHAIN.md): versions, native config, signing.
- [AGENT-GUARDRAILS](docs/architecture/AGENT-GUARDRAILS.md): common traps.
- Sub-agent definitions: `.claude/agents/scout.md`, `.claude/agents/builder.md`.
