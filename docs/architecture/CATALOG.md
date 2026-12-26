# Catalog

Mushir's catalog is a read-only SQLite file of movies and TV titles. It is bundled
as asset parts, copied to disk on first launch and attached to the user
database as schema `catalog`. It is not in this repo (see Data terms).

## Schema

The source of truth is `SCHEMA`, `FTS_SCHEMA` and `INDEXES` in
`tool/build_catalog.py`. Read them for exact types. The test catalog
(`createCatalog` in `test/support/test_catalog.dart`) copies the same shape with
fake rows. Tables:

| Table | Columns |
| --- | --- |
| `titles` | `id`, `type` (`movie` or `tv`), `title`, `original_title`, `overview`, `tagline`, `release_date`, `year`, `runtime`, `seasons`, `episodes`, `status`, `original_language`, `countries`, `genre_ids` (JSON text), `keywords`, `cast_names`, `directors`, `poster_path`, `backdrop_path`, `trailer_key`, `vote_average`, `vote_count`, `popularity`, `score`. Primary key `(id, type)`. Ids repeat across types. |
| `title_genres` | `type`, `genre_id`, `title_id` |
| `related` | `title_id`, `type`, `source` (`recommendation` or `similar`), `position`, `related_id`, `in_catalog` (0 or 1) |
| `external_titles` | `id`, `type`, `title`, `original_title`, `release_date`, `year`, `vote_average`, `vote_count`. Kept for the app's queries; always empty in a built catalog. |
| `titles_fts` | FTS5 index over `title`, `original_title`, `cast_names`, `directors`, built from `titles`, with `columnsize=0` |
| `meta` | `key`, `value`: schema version, build time, counts, thresholds, source file names. The app does not read it. |

`related` links only catalog titles, so `in_catalog` is always 1 in a build.
The app still handles `in_catalog = 0` rows through `external_titles`.

Indexes on `titles`: `idx_titles_popularity`, `idx_titles_score`,
`idx_titles_votes`, and `idx_titles_year` on `(type, year DESC, release_date DESC)`.
The browse queries rely on them.

`poster_path` and `backdrop_path` are TMDB image paths. The app builds the URL
in `lib/shared/titles/models/title_format.dart` and loads it from
`image.tmdb.org`.

## Building and packing

Full path: TMDB JSON dumps -> `tool/build_catalog.py` -> `catalog.db` ->
`tool/pack_catalog.py` -> `assets/catalog/`.

The dumps are not provided with this repo. You make them yourself from the
TMDB API, under its terms.

### 1. Build catalog.db

```bash
python3 tool/build_catalog.py --input-dir path/to/dumps [--out catalog.db] \
  [--min-rating 6.0] [--min-votes 100]
```

`--input-dir` can be replaced by the `LOCAL_MOVIES_JSON` environment variable.
`--out` defaults to `catalog.db` in the repo root (git-ignored).

Expected dumps, in the input folder:

- `movies-*.json` and `shows-*.json`. Files are read only.
- Each file is pretty-printed `{ "meta": {...}, "items": [ ... ] }`. `meta.type`
  is `tv` for shows, and `meta.saved` is the item count. The script checks that
  it parsed exactly that many items.
- Items use TMDB field names (`title` or `name`, `genres`, `credits`,
  `keywords`, `videos`, `recommendations`, `similar`, ...). See `map_title` and `map_related`.

The script keeps titles with `vote_average >= --min-rating` and
`vote_count >= --min-votes` (defaults 6.0 and 100), removes duplicates, scores
titles, keeps related links only between kept titles, builds the indexes and
FTS table, and checks the result before it moves the file into place. The
script does not filter by year; the release years depend on the dumps.

`tool/test_build_catalog.py` tests it. One curated build (rating 6+, 100+ votes, years 1960 to 2026) has 16,478
movies and 4,424 shows, about 37 MB in 5 parts. The script does not enforce that.

### 2. Pack for the app

```bash
python3 tool/pack_catalog.py path/to/catalog.db [out_dir]
```

`tool/pack_catalog.py` splits the file into 8 MB parts and writes
`assets/catalog/part-000.bin`, `part-001.bin`, ... plus `manifest.json`:

```json
{ "version": "<sha256 of the whole file>", "bytes": 123, "parts": 5 }
```

The parts and manifest are git-ignored (`assets/catalog/*`); only
`assets/catalog/README.md` is tracked. `pubspec.yaml` lists the folder as assets.

## Install flow

`CatalogInstaller` (`lib/core/catalog/catalog_installer.dart`), driven by
`catalogInstallProvider`:

1. Read `manifest.json`.
2. If `catalog.version` matches the manifest and `catalog.db` has the manifest
   size, stop. Only the manifest was read.
3. Otherwise delete any old `catalog.db.part`, then append each asset part to
   it one at a time. The whole file is never in memory. Progress is
   `parts done / parts`.
4. Check the written size equals `bytes`. If not, delete the partial file and
   fail.
5. Rename `catalog.db.part` to `catalog.db` (atomic), then write the version
   through a temp file and rename it too.

An interrupted install leaves only `catalog.db.part`, which the next launch
discards. A failed run is forgotten, so the next call retries. Concurrent
callers share one run. With no packed catalog the manifest load fails and the
app shows "Could not set up your library".

## Your data survives an update

User data is in a separate file, `movies.sqlite` in the documents directory
(`AppDatabase`, tables `user_marks` and `app_state`). The catalog is in the
application support directory. A new catalog version replaces only
`catalog.db`. Marks refer to titles by `(title_id, type)`, so they keep working
as long as ids stay stable. A delete and reinstall erases user data; the
manual export and import in `lib/shared/backup/` is the way to keep it.

The app never writes to the catalog. The bundled SQLite does not enable URI
filenames, so a read-only attach is not used; the rule is by convention.

Changing the user schema means a drift migration with a `schemaVersion` bump.
It needs the maintainer's approval. `test/core/database/migration_test.dart`
covers the upgrade.

## Data terms

The data comes from TMDB. TMDB's terms do not allow redistributing it, so no
catalog is committed, and the terms also limit caching to 6 months. Build a
catalog yourself from the TMDB API under those terms:
https://www.themoviedb.org/api-terms-of-use

This product uses the TMDB API but is not endorsed or certified by TMDB.
