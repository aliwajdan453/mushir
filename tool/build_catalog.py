#!/usr/bin/env python3
"""Build the curated catalog.db (SQLite + FTS5) from the TMDB movies-*.json / shows-*.json dumps.

Only titles with vote_average >= min_rating and vote_count >= min_votes are kept, and
related rows only link kept titles of the same type. Inputs are opened read-only.

Each dump is pretty-printed `{ "meta": {...}, "items": [ ... ] }`; items are
streamed in binary chunks (files are up to 2 GB) and parsed one at a time.
"""
from __future__ import annotations

import argparse
import glob
import json
import os
import sqlite3
import sys
import time
from concurrent.futures import ProcessPoolExecutor
from datetime import datetime, timezone
from typing import Any, Iterator

SCHEMA_VERSION = 1
ITEMS_MARKER = b'"items": [\n'
ITEM_SEP = b"\n    },\n"
CHUNK_SIZE = 1 << 24
BAYES_M = 200
BAYES_MIN_VOTES = 50

SCHEMA = """
CREATE TABLE titles(
 id INTEGER NOT NULL, type TEXT NOT NULL,
 title TEXT NOT NULL, original_title TEXT, overview TEXT NOT NULL DEFAULT '', tagline TEXT,
 release_date TEXT, year INTEGER,
 runtime INTEGER,
 seasons INTEGER, episodes INTEGER, status TEXT,
 original_language TEXT NOT NULL, countries TEXT NOT NULL DEFAULT '',
 genre_ids TEXT NOT NULL DEFAULT '[]',
 keywords TEXT NOT NULL DEFAULT '', cast_names TEXT NOT NULL DEFAULT '', directors TEXT NOT NULL DEFAULT '',
 poster_path TEXT, backdrop_path TEXT, trailer_key TEXT,
 vote_average REAL NOT NULL, vote_count INTEGER NOT NULL, popularity REAL NOT NULL,
 score REAL NOT NULL,
 PRIMARY KEY(id, type));
CREATE TABLE title_genres(type TEXT NOT NULL, genre_id INTEGER NOT NULL, title_id INTEGER NOT NULL,
 PRIMARY KEY(type, genre_id, title_id)) WITHOUT ROWID;
CREATE TABLE related(title_id INTEGER NOT NULL, type TEXT NOT NULL, source TEXT NOT NULL,
 position INTEGER NOT NULL, related_id INTEGER NOT NULL, in_catalog INTEGER NOT NULL,
 PRIMARY KEY(title_id, type, source, position)) WITHOUT ROWID;
CREATE TABLE external_titles(id INTEGER NOT NULL, type TEXT NOT NULL, title TEXT NOT NULL,
 original_title TEXT, release_date TEXT, year INTEGER, vote_average REAL, vote_count INTEGER,
 PRIMARY KEY(id, type)) WITHOUT ROWID;
CREATE TABLE meta(key TEXT PRIMARY KEY, value TEXT NOT NULL);
"""

FTS_SCHEMA = """
CREATE VIRTUAL TABLE titles_fts USING fts5(title, original_title, cast_names, directors,
 content='titles', content_rowid='rowid', tokenize='unicode61 remove_diacritics 2', prefix='2 3', columnsize=0);
"""

INDEXES = """
CREATE INDEX idx_titles_popularity ON titles(type, popularity DESC);
CREATE INDEX idx_titles_score ON titles(type, score DESC);
CREATE INDEX idx_titles_votes ON titles(type, vote_count DESC);
CREATE INDEX idx_titles_year ON titles(type, year DESC, release_date DESC);
"""

TITLE_COLS = (
    "id,type,title,original_title,overview,tagline,release_date,year,runtime,seasons,episodes,"
    "status,original_language,countries,genre_ids,keywords,cast_names,directors,poster_path,"
    "backdrop_path,trailer_key,vote_average,vote_count,popularity,score"
)


# ---------------------------------------------------------------- parsing

def read_meta_and_items(path: str, chunk_size: int = CHUNK_SIZE) -> tuple[dict, Iterator[dict]]:
    """Return (meta, item iterator); items are streamed, never loaded whole."""
    f = open(path, "rb")
    buf = b""
    idx = -1
    while idx < 0:
        chunk = f.read(chunk_size)
        if not chunk:
            f.close()
            raise ValueError(f"{path}: no '\"items\": [' marker found")
        buf += chunk
        idx = buf.find(ITEMS_MARKER)
    head_end = buf.rfind(b'"items"', 0, idx + 10)
    meta = json.loads(buf[:head_end].rstrip().rstrip(b",") + b"}")["meta"]
    return meta, _iter_items(f, buf[idx + len(ITEMS_MARKER):], chunk_size)


def _iter_items(f: Any, buf: bytes, chunk_size: int) -> Iterator[dict]:
    with f:
        while True:
            parts = buf.split(ITEM_SEP)
            buf = parts.pop()
            for part in parts:
                yield json.loads(part + b"\n    }")
            chunk = f.read(chunk_size)
            if not chunk:
                break
            buf += chunk
    end = buf.rfind(b"\n    }")
    if end >= 0:  # last item has no trailing comma
        yield json.loads(buf[: end + 6])


# ---------------------------------------------------------------- mapping

def clean(value: Any) -> str | None:
    """Trimmed string or None when empty/not a string."""
    if isinstance(value, str):
        value = value.strip()
        return value or None
    return None


def year_of(date: str | None) -> int | None:
    if date and len(date) >= 4 and date[:4].isdigit():
        return int(date[:4])
    return None


def positive(value: Any) -> int | None:
    return int(value) if isinstance(value, (int, float)) and value > 0 else None


def names(entries: Any, limit: int | None = None) -> list[str]:
    out: list[str] = []
    for e in entries or []:
        n = clean(e.get("name")) if isinstance(e, dict) else None
        if n and n not in out:
            out.append(n)
    return out[:limit] if limit else out


def top_cast(item: dict) -> str:
    cast = (item.get("credits") or {}).get("cast") or (item.get("aggregate_credits") or {}).get("cast") or []
    cast = sorted(cast, key=lambda c: c.get("order", 10**6))
    return ", ".join(names(cast, 5))


def pick_trailer(item: dict) -> str | None:
    vids = [v for v in (item.get("videos") or {}).get("results") or []
            if v.get("site") == "YouTube" and v.get("key")]
    for kind, official_only in (("Trailer", True), ("Trailer", False), ("Teaser", False)):
        for v in vids:
            if v.get("type") == kind and (v.get("official") or not official_only):
                return v["key"]
    return None


def tv_runtime(item: dict) -> int | None:
    runs = item.get("episode_run_time") or []
    return positive(runs[0] if runs else None) or positive((item.get("last_episode_to_air") or {}).get("runtime"))


def countries_of(item: dict) -> str:
    codes = item.get("origin_country") or [c.get("iso_3166_1") for c in item.get("production_countries") or []]
    return ",".join(c for c in codes if c)


def map_title(item: dict, kind: str) -> tuple | None:
    """Item -> row tuple in TITLE_COLS order minus score; None when it has no title."""
    is_tv = kind == "tv"
    title = clean(item.get("name" if is_tv else "title")) or clean(item.get("original_name" if is_tv else "original_title"))
    if title is None or not isinstance(item.get("id"), int):
        return None
    date = clean(item.get("first_air_date" if is_tv else "release_date"))
    kw = item.get("keywords") or {}
    keywords = names(kw.get("results" if is_tv else "keywords"))
    if is_tv:
        directors, runtime = names(item.get("created_by")), tv_runtime(item)
        seasons, episodes = item.get("number_of_seasons"), item.get("number_of_episodes")
    else:
        crew = (item.get("credits") or {}).get("crew") or []
        directors = names([c for c in crew if c.get("job") == "Director"])
        runtime, seasons, episodes = positive(item.get("runtime")), None, None
    genre_ids = [g["id"] for g in item.get("genres") or [] if isinstance(g.get("id"), int)]
    return (
        item["id"], kind, title, clean(item.get("original_name" if is_tv else "original_title")),
        clean(item.get("overview")) or "", clean(item.get("tagline")), date, year_of(date), runtime,
        seasons, episodes, clean(item.get("status")), clean(item.get("original_language")) or "",
        countries_of(item), json.dumps(genre_ids), ", ".join(keywords), top_cast(item),
        ", ".join(directors), clean(item.get("poster_path")), clean(item.get("backdrop_path")),
        pick_trailer(item), float(item.get("vote_average") or 0), int(item.get("vote_count") or 0),
        float(item.get("popularity") or 0),
    )


def map_related(item: dict, kind: str) -> list[tuple]:
    """Related rows (title_id, type, source, pos, related_id); pos is the TMDB position."""
    rows: list[tuple] = []
    for source, key in (("recommendation", "recommendations"), ("similar", "similar")):
        for pos, r in enumerate((item.get(key) or {}).get("results") or []):
            if isinstance(r.get("id"), int):
                rows.append((item["id"], kind, source, pos, r["id"]))
    return rows


def parse_file(path: str, chunk_size: int = CHUNK_SIZE, min_rating: float = 0.0,
               min_votes: int = 0) -> dict:
    """Parse one dump into rows, dropping low-rated items. Runs in a worker process."""
    meta, items = read_meta_and_items(path, chunk_size)
    kind = "tv" if meta.get("type") == "tv" else "movie"
    titles: list[tuple] = []
    related: list[tuple] = []
    count = skipped = 0
    filtered = {"rating": 0, "votes": 0}
    for item in items:
        count += 1
        row = map_title(item, kind)
        if row is None:
            skipped += 1
        elif row[21] < min_rating:
            filtered["rating"] += 1
        elif row[22] < min_votes:
            filtered["votes"] += 1
        else:
            titles.append(row)
            related.extend(map_related(item, kind))
    return {"path": path, "type": kind, "saved": meta.get("saved"), "count": count,
            "skipped": skipped, "filtered": filtered, "titles": titles, "related": related}


# ---------------------------------------------------------------- merge

def bayes_means(titles: list[tuple]) -> dict[str, float]:
    """C per type: mean vote_average over titles with >= BAYES_MIN_VOTES votes."""
    sums: dict[str, list[float]] = {}
    for t in titles:
        if t[22] >= BAYES_MIN_VOTES:
            s = sums.setdefault(t[1], [0.0, 0])
            s[0] += t[21]
            s[1] += 1
    return {k: v[0] / v[1] for k, v in sums.items() if v[1]}


def with_score(t: tuple, c: float) -> tuple:
    v, r = t[22], t[21]
    return t + ((v / (v + BAYES_M)) * r + (BAYES_M / (v + BAYES_M)) * c,)


def merge(results: list[dict]) -> dict:
    """Combine per-file results: dedupe, order, score, keep only links between kept titles."""
    seen: set[tuple[int, str]] = set()
    titles: list[tuple] = []
    related: list[tuple] = []
    dupes = 0
    for res in sorted(results, key=lambda r: r["path"]):
        kept: set[int] = set()
        for t in res["titles"]:
            if (t[0], t[1]) in seen:
                dupes += 1
            else:
                seen.add((t[0], t[1]))
                kept.add(t[0])
                titles.append(t)
        related.extend(r for r in res["related"] if r[0] in kept)
    # rowid order = default browse order (popularity)
    titles.sort(key=lambda t: (t[1], -t[23], t[0]))
    related = sorted(r + (1,) for r in related if r[0] != r[4] and (r[4], r[1]) in seen)
    means = bayes_means(titles)
    return {"titles": [with_score(t, means.get(t[1], 0.0)) for t in titles],
            "related": related, "dupes": dupes, "means": means}


# ---------------------------------------------------------------- database

def write_db(path: str, data: dict, meta: dict[str, str]) -> None:
    db = sqlite3.connect(path)
    db.execute("PRAGMA page_size=4096")
    db.execute("PRAGMA journal_mode=OFF")
    db.execute("PRAGMA synchronous=OFF")
    db.executescript(SCHEMA)
    marks = ",".join("?" * 25)
    db.executemany(f"INSERT INTO titles({TITLE_COLS}) VALUES({marks})", data["titles"])
    genres = [(t[1], g, t[0]) for t in data["titles"] for g in json.loads(t[14])]
    db.executemany("INSERT OR IGNORE INTO title_genres VALUES(?,?,?)", genres)
    db.executemany("INSERT INTO related VALUES(?,?,?,?,?,?)", data["related"])
    db.executemany("INSERT INTO meta VALUES(?,?)", sorted(meta.items()))
    db.executescript(INDEXES)
    db.commit()
    db.execute("ANALYZE")
    # VACUUM may renumber implicit rowids, so do it before the FTS index is built.
    db.execute("VACUUM")
    db.executescript(FTS_SCHEMA)
    db.execute("INSERT INTO titles_fts(titles_fts) VALUES('rebuild')")
    db.execute("INSERT INTO titles_fts(titles_fts) VALUES('optimize')")
    db.commit()
    db.execute("PRAGMA user_version=1")
    db.execute("PRAGMA journal_mode=DELETE")
    db.commit()
    db.close()


def verify(path: str, min_rating: float, min_votes: int) -> None:
    """Raise ValueError when the finished DB breaks a catalog rule."""
    db = sqlite3.connect(path)  # the check command is an INSERT, so not read-only
    try:
        def n(sql: str, *args: Any) -> int:
            return db.execute(sql, args).fetchone()[0]

        def need(ok: bool, msg: str) -> None:
            if not ok:
                raise ValueError(f"verify: {msg}")

        need(db.execute("PRAGMA integrity_check").fetchall() == [("ok",)], "integrity_check failed")
        try:
            db.execute("INSERT INTO titles_fts(titles_fts, rank) VALUES('integrity-check', 1)")
        except sqlite3.DatabaseError as e:
            raise ValueError(f"verify: fts integrity-check failed: {e}") from e
        need(n("PRAGMA user_version") == 1, "user_version != 1")
        need(n("SELECT COUNT(*) FROM titles WHERE type='movie'") > 0, "no movies")
        need(n("SELECT COUNT(*) FROM titles WHERE type='tv'") > 0, "no shows")
        need(n("SELECT COUNT(*) FROM titles WHERE vote_average < ? OR vote_count < ?",
               min_rating, min_votes) == 0, "titles below threshold")
        need(n("SELECT COUNT(*) FROM related r WHERE r.title_id = r.related_id OR r.in_catalog != 1 "
               "OR NOT EXISTS (SELECT 1 FROM titles t WHERE t.id = r.title_id AND t.type = r.type) "
               "OR NOT EXISTS (SELECT 1 FROM titles t WHERE t.id = r.related_id AND t.type = r.type)") == 0,
             "related rows with missing endpoint, self link or in_catalog != 1")
        need(n("SELECT COUNT(*) FROM title_genres g WHERE NOT EXISTS "
               "(SELECT 1 FROM titles t WHERE t.id = g.title_id AND t.type = g.type)") == 0,
             "title_genres orphans")
        need(n("SELECT COUNT(*) FROM external_titles") == 0, "external_titles not empty")
    except sqlite3.DatabaseError as e:
        raise ValueError(f"verify: {e}") from e
    finally:
        db.close()


def build(input_dir: str, out: str, min_rating: float = 6.0, min_votes: int = 100,
          chunk_size: int = CHUNK_SIZE, workers: int | None = None) -> dict:
    real_in, real_out = os.path.realpath(input_dir), os.path.realpath(out)
    if os.path.commonpath([real_in, real_out]) == real_in:
        raise ValueError(f"refusing to write {out} inside input dir {input_dir}")
    files = sorted(glob.glob(os.path.join(input_dir, "movies-*.json"))
                   + glob.glob(os.path.join(input_dir, "shows-*.json")))
    if not files:
        raise FileNotFoundError(f"no movies-*.json / shows-*.json in {input_dir}")
    workers = workers or min(len(files), os.cpu_count() or 1)
    args = ([chunk_size] * len(files), [min_rating] * len(files), [min_votes] * len(files))
    if workers == 1:
        results = [parse_file(*a) for a in zip(files, *args)]
    else:
        with ProcessPoolExecutor(workers) as ex:
            results = list(ex.map(parse_file, files, *args))
    for r in results:
        if r["count"] != r["saved"]:
            raise ValueError(f"{r['path']}: parsed {r['count']} items but meta.saved={r['saved']}")
    data = merge(results)
    kinds = ("movie", "tv")
    counts = {k: sum(1 for t in data["titles"] if t[1] == k) for k in kinds}
    with_rel = {(r[0], r[1]) for r in data["related"]}
    no_related = {k: sum(1 for t in data["titles"] if t[1] == k and (t[0], k) not in with_rel)
                  for k in kinds}
    filtered = {k: {w: sum(r["filtered"][w] for r in results if r["type"] == k)
                    for w in ("rating", "votes")} for k in kinds}
    meta = {
        "schema_version": str(SCHEMA_VERSION),
        "built_at": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "movie_count": str(counts["movie"]), "tv_count": str(counts["tv"]),
        "min_rating": str(min_rating), "min_votes": str(min_votes),
        "source_files": ",".join(os.path.basename(p) for p in files),
    }
    tmp = f"{out}.tmp-{os.getpid()}"
    try:
        write_db(tmp, data, meta)
        verify(tmp, min_rating, min_votes)
        os.replace(tmp, out)
    finally:
        if os.path.exists(tmp):
            os.remove(tmp)
    return {"counts": counts, "skipped_no_title": sum(r["skipped"] for r in results),
            "dupes": data["dupes"], "filtered": filtered, "related": len(data["related"]),
            "no_related": no_related, "bytes": os.path.getsize(out), "means": data["means"],
            "per_file": {os.path.basename(r["path"]): (r["count"], r["saved"]) for r in results}}


def main() -> int:
    here = os.path.dirname(os.path.abspath(__file__))
    ap = argparse.ArgumentParser(description="Build the curated catalog.db from TMDB dumps")
    ap.add_argument("--input-dir", default=os.environ.get("LOCAL_MOVIES_JSON"),
                    help="folder with the TMDB dumps (or set LOCAL_MOVIES_JSON)")
    ap.add_argument("--out", default=os.path.join(os.path.dirname(here), "catalog.db"))
    ap.add_argument("--min-rating", type=float, default=6.0)
    ap.add_argument("--min-votes", type=int, default=100)
    args = ap.parse_args()
    if not args.input_dir:
        ap.error("--input-dir or LOCAL_MOVIES_JSON is required")
    start = time.time()
    stats = build(args.input_dir, args.out, args.min_rating, args.min_votes)
    print(json.dumps(stats, indent=2))
    print(f"built {args.out} ({stats['bytes']} bytes) in {time.time() - start:.1f}s")
    return 0


if __name__ == "__main__":
    sys.exit(main())
