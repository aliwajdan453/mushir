# Mushir

Mushir is an offline Flutter app for Android and iPhone. It ships a movie and TV
catalog on the device, lets you mark what you have seen, and suggests what to
watch next from that history. Repository:
https://github.com/aliwajdan453/mushir

There is no backend, no account and no analytics. Network use is poster
images from `image.tmdb.org` and the on-device model downloads you start from
Ask AI (from `huggingface.co`).

## Features

- First launch copies the bundled catalog to disk, with a progress screen.
- Onboarding: a short intro, then pick titles you like from new releases and
  highly rated ones, or skip.
- Discover: a swipe deck of unseen titles, movies or TV. Mark watched, pass,
  rate or add to your watchlist.
- Library: browse, search, filter (all, watched, rated, not interested), filter
  by genre and sort (popular, top rated, newest).
- My List: your watchlist and your favorites.
- Detail: poster, summary, credits and related titles. Rate 1 to 5 with an
  optional review, add to the watchlist or favorites, mark watched or not
  interested.
- Posters are cached on the phone. Ones not shown for 7 days are deleted.

## How suggestions work

Suggestions are a database query, not a model. `candidatesSql` in
`lib/shared/titles/repo/title_repository.dart` takes the titles you watched and
liked (no rating, or 4 and up) and collects the titles linked to them in the
catalog. A "recommendation" link counts 3 times a "similar" link, and a link
counts less the further down the list it sits. Titles linked from anything you
rated 2 or lower are removed. If the query returns too few, the deck is topped
up with the most popular titles you have not marked. Titles on your watchlist
or in your favorites are never suggested.

## Stack

Flutter 3.50 / Dart 3.14, Riverpod 3 with code generation, drift (SQLite),
freezed, go_router, `material_ui`. See `pubspec.yaml`.

## Quick start

Requirements: Flutter 3.50.1 or newer on the stable channel, Xcode for iOS,
Android Studio for Android, and Python 3 for the catalog tool.

```bash
git clone https://github.com/aliwajdan453/mushir.git
cd mushir
bash tool/setup.sh        # flutter pub get + build_runner
```

Generated code is never committed, so the project does not compile until
`tool/setup.sh` has run. Run it after every clone.

### Add a catalog

The catalog is not in this repo (see Data and licences). Without it the app
shows "Could not set up your library". Build one from TMDB JSON dumps (you make
the dumps yourself; none are provided), then pack it. Details in
[CATALOG.md](docs/architecture/CATALOG.md):

```bash
python3 tool/build_catalog.py --input-dir path/to/dumps --out catalog.db
python3 tool/pack_catalog.py catalog.db
```

This writes `manifest.json` and `part-NNN.bin` into `assets/catalog/`. Those
files are git-ignored.

### Run

```bash
flutter run
```

For a local iOS build, create the ignored file `ios/Flutter/Signing.xcconfig`
with one line: `DEVELOPMENT_TEAM = <your team id>`.

## Project structure

```
lib/
  main.dart      entry point
  app/           composes the app: gate, home shell, MaterialApp
  core/          infrastructure: catalog install, database, design system, router
  shared/        code used by two or more features
  modules/       features: detail, discover, launch, library, my_list, onboarding
test/            mirrors lib/, plus test/support (fake providers, test catalog)
tool/            setup.sh, verify.sh, build_catalog.py, pack_catalog.py
docs/            architecture notes
```

Each module uses only the folders it needs from `models/`, `repo/`,
`providers/`, `view_models/`, `views/` and `widgets/`. Modules never import
each other.

## Architecture in brief

- Dependencies run one way: view, view model, repository, database.
- Marks (rating, watched, not interested) have one writer, `Marks`, which also
  tells open screens what changed.
- Navigation goes through `AppNavigator`; go_router stays inside
  `lib/core/router/`.
- All generated code lives in `lib/generated/`.

Details: [ARCHITECTURE](docs/architecture/ARCHITECTURE.md),
[RIVERPOD](docs/architecture/RIVERPOD.md),
[CODEGEN](docs/architecture/CODEGEN.md),
[CODING-STANDARDS](docs/architecture/CODING-STANDARDS.md),
[ERROR-HANDLING](docs/architecture/ERROR-HANDLING.md),
[DESIGN-SYSTEM](docs/architecture/DESIGN-SYSTEM.md),
[CATALOG](docs/architecture/CATALOG.md),
[TOOLCHAIN](docs/architecture/TOOLCHAIN.md),
[AGENT-GUARDRAILS](docs/architecture/AGENT-GUARDRAILS.md).

## Tests and checks

```bash
bash tool/verify.sh
```

It runs `dart format`, `flutter analyze`, `flutter test`, then fails if any
generated file is tracked by git. A fresh clone passes without a catalog.

Two optional tests are skipped unless you set an environment variable:

- `CATALOG_DB=/path/to/catalog.db` runs timing and query-plan checks on a real
  catalog (`test/shared/titles/real_catalog_test.dart`).
- `V1_MOVIES_DB=/path/to/old.sqlite` runs the upgrade test from the first
  database version (`test/core/database/migration_test.dart`).

## Ask AI

The Ask AI tab runs a small language model on the phone (LiteRT-LM through
`flutter_edge_ai`, Android arm64 and iPhone). The tab lists five models, with
one button that downloads (once) and loads the selected one.
When it is loaded, a chat opens: ask about movies or shows, and the model
remembers the earlier messages of that chat. Replies render as markdown; the
model's text never loads images or opens links. The model can call two functions
in the app: `search_catalog` finds unseen titles by genre, person, era, length,
language or "like X", ranked by your watch history, and `get_title_details`
reads one title's plot, cast and your rating. The app fills in what the model
missed in your message, and searches by itself when the model does not. Each
call is a line above the reply; tap it for the filters and the titles found.
Gemma also reads your favorites, reviews and a short taste summary, which
includes what you often mark not interested. The other models are too small to
keep those apart from the suggestions, so they do not get them.
What you say you dislike ("I can't stand gore") is kept for the rest of the chat and
left out of every search; this relies on catalog keywords, so an untagged title can slip through.
A reply line that names a catalog title becomes a tile
with the catalog's poster, year and score; other lines stay text. The
model name in the chat bar opens the model sheet; switching starts a new chat. The
ring beside it shows how full the model's context is; tap it for the numbers.
Each chat is one row in `ai_sessions.sqlite` in the documents folder, separate
from your marks, with the request, the prompt, the model's actions, the reply and timings (see
the info button in the chat). TMDB's API terms restrict using its data with
machine-learning or AI applications, so settle the data source terms before
shipping this.

How a model is chosen, downloaded and removed:

- Preselected by RAM: Qwen3 0.6B under 6 GB, Qwen2.5 1.5B from 6 GB. A
  suitable model that is already downloaded wins. A model that needs more RAM
  than the phone has can still be picked, after a warning.
- Downloads use Wi-Fi only, never mobile data. If Wi-Fi drops, the download
  waits and continues by itself. Other failures are retried 3 times before
  Retry appears.
- A download needs the size of the model plus 500 MB of free space.
- The trash button on a downloaded model deletes its file. Chats stay.
- CPU or GPU is shown only when both can run the model. Android runs on CPU
  only: on a 4 GB Redmi Note 11, Qwen3 0.6B on GPU used up the memory and
  Android closed the app.
- LFM2.5 350M and Qwen3.5 0.8B are no longer offered, as they cannot call
  functions. Their files are deleted the next time the engine starts.

## Data backup

Your marks, ratings, reviews and AI chats live only on the phone, so a delete
and reinstall erases them. To keep them, open My List, tap the menu and choose
Export data. Share the `mushir-backup-YYYY-MM-DD.json` file to Files, WhatsApp
or anywhere else. After reinstalling, choose Import data in My List, or Import
a backup on the first screen.

- Included: every mark (watched, rating, favorite, watchlist, not interested,
  review, dates), the onboarding flag and all saved AI sessions with their turns.
- Not included: the catalog, downloaded model files and posters.
- Export is manual; nothing is backed up on its own.
- The file is not encrypted. It contains your reviews and AI chats, so share it
  only with yourself.
- Import checks the whole file first, asks you to confirm, and keeps whichever
  mark was changed last. Importing the same file twice changes nothing.

## Roadmap and known gaps

Planned, not built:


- Undo in Discover. The logic exists (`Marks.restore`), but no screen offers it.
- An in-app credit for TMDB (an About screen). Today the notice is only in
  this README.
- Release signing: release builds still use the debug keys.

## Contributing

Read [AGENTS.md](AGENTS.md) and [RULES.md](RULES.md) first. They are written
for AI coding agents but apply to people too: state the scope, stay inside it,
and run `bash tool/verify.sh` before you say you are done. Never commit
generated code, secrets or catalog data.

## Data and licences

- Code: MIT, see [LICENSE](LICENSE).
- Font: Plus Jakarta Sans, SIL Open Font License 1.1, see
  [assets/fonts/OFL.txt](assets/fonts/OFL.txt).
- Movie data and posters come from TMDB. The catalog is not in this repo
  because TMDB's terms do not allow redistributing it, and they limit caching
  to 6 months. Make your own from the TMDB API under its terms:
  https://www.themoviedb.org/api-terms-of-use

This product uses the TMDB API but is not endorsed or certified by TMDB.
