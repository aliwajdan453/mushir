import hashlib
import json
import os
import sqlite3
import tempfile
import shutil
import unittest
from unittest import mock

import build_catalog as bc


def dump(path: str, kind: str, items: list[dict], saved: int | None = None) -> None:
    meta = {"source": "tmdb", "type": kind, "saved": len(items) if saved is None else saved}
    body = json.dumps({"meta": meta, "items": items}, indent=2, ensure_ascii=False)
    with open(path, "w", encoding="utf-8") as f:
        f.write(body)


def movie(i: int, title: str, **kw) -> dict:
    m = {"id": i, "title": title, "original_title": title, "overview": " hi ", "tagline": "",
         "release_date": "2023-07-21", "runtime": 100, "genres": [{"id": 18, "name": "Drama"}],
         "origin_country": ["US"], "original_language": "en", "vote_average": 8.0,
         "vote_count": 1000, "popularity": 50.0, "poster_path": "/p.jpg",
         "keywords": {"keywords": [{"name": "war"}, {"name": "bomb"}]},
         "credits": {"cast": [{"name": "B", "order": 1}, {"name": "A", "order": 0}],
                     "crew": [{"name": "Nolan", "job": "Director"}, {"name": "X", "job": "Editor"}]},
         "videos": {"results": [{"site": "YouTube", "type": "Teaser", "key": "tea"},
                                {"site": "YouTube", "type": "Trailer", "official": True, "key": "tr"}]},
         "recommendations": {"results": [{"id": 2, "title": "In Cat"}, {"id": 99, "title": "Outside"},
                                         {"id": 7, "title": "Lowrated"}, {"id": 1, "title": "Self"}]},
         "similar": {"results": [{"id": 99, "title": "Outside"}, {"id": 7, "title": "Lowrated"},
                                 {"id": 8, "title": "Boundary"}]}}
    m.update(kw)
    return m


def show(i: int, name: str, **kw) -> dict:
    s = {"id": i, "name": name, "original_name": name, "first_air_date": "2022-01-01",
         "episode_run_time": [], "last_episode_to_air": {"runtime": 45}, "number_of_seasons": 2,
         "number_of_episodes": 16, "created_by": [{"name": "Creator"}], "origin_country": ["GB"],
         "original_language": "en", "genres": [{"id": 10765}], "vote_average": 7.0, "vote_count": 100,
         "popularity": 5, "keywords": {"results": [{"name": "dark"}]},
         "aggregate_credits": {"cast": [{"name": "Agg", "order": 0}]},
         "recommendations": {"results": [{"id": 2, "name": "Movie-only id"}, {"id": 4, "name": "Other"}]}}
    s.update(kw)
    return s


class CatalogTest(unittest.TestCase):
    def setUp(self) -> None:
        self.tmp = tempfile.TemporaryDirectory()
        self.dir = os.path.join(self.tmp.name, "in")
        os.mkdir(self.dir)
        self.out = os.path.join(self.tmp.name, "catalog.db")
        self.movies = [
            movie(1, "Oppenheimer", popularity=50.0), movie(2, "Shōgun Movie", popularity=50.0, recommendations={}, similar={}),
            movie(7, "Lowrated", vote_average=5.9, vote_count=5000),
            movie(8, "Boundary", vote_average=6.0, vote_count=100, popularity=70.0),
            movie(9, "Fewvotes", vote_average=9.0, vote_count=99),
        ]
        self.shows = [show(1, "Wednesday"), show(4, "Second Show", popularity=9), show(3, "")]
        self.write()

    def write(self) -> None:
        dump(os.path.join(self.dir, "movies-2023.json"), "movie", self.movies)
        dump(os.path.join(self.dir, "shows-2022.json"), "tv", self.shows)

    def tearDown(self) -> None:
        self.tmp.cleanup()

    def build(self, **kw) -> dict:
        # tiny chunks force the item separator to straddle chunk boundaries
        return bc.build(self.dir, self.out, chunk_size=7, workers=1, **kw)

    def q(self, sql: str, *args) -> list:
        db = sqlite3.connect(self.out)
        try:
            return db.execute(sql, args).fetchall()
        finally:
            db.close()

    def test_chunk_boundaries(self) -> None:
        for size in (1, 5, 13, 1 << 20):
            meta, items = bc.read_meta_and_items(os.path.join(self.dir, "movies-2023.json"), size)
            self.assertEqual(meta["saved"], 5)
            self.assertEqual([i["id"] for i in items], [1, 2, 7, 8, 9])

    def test_mapping_and_same_id(self) -> None:
        stats = self.build()
        self.assertEqual(stats["counts"], {"movie": 3, "tv": 2})
        self.assertEqual(stats["skipped_no_title"], 1)
        db = sqlite3.connect(self.out)
        cols = [d[0] for d in db.execute("SELECT * FROM titles").description]
        m = dict(zip(cols, db.execute("SELECT * FROM titles WHERE id=1 AND type='movie'").fetchone()))
        self.assertEqual((m["overview"], m["tagline"], m["year"], m["runtime"]), ("hi", None, 2023, 100))
        self.assertEqual((m["trailer_key"], m["cast_names"], m["directors"]), ("tr", "A, B", "Nolan"))
        self.assertEqual((m["keywords"], m["countries"], m["genre_ids"]), ("war, bomb", "US", "[18]"))
        t = dict(zip(cols, db.execute("SELECT * FROM titles WHERE id=1 AND type='tv'").fetchone()))
        self.assertEqual((t["runtime"], t["seasons"], t["episodes"]), (45, 2, 16))
        self.assertEqual((t["directors"], t["cast_names"], t["keywords"]), ("Creator", "Agg", "dark"))
        self.assertGreater(m["score"], 0)
        self.assertEqual(db.execute("PRAGMA user_version").fetchone()[0], 1)
        meta = dict(db.execute("SELECT key,value FROM meta"))
        self.assertEqual((meta["movie_count"], meta["min_rating"], meta["min_votes"]), ("3", "6.0", "100"))
        self.assertEqual(meta["source_files"], "movies-2023.json,shows-2022.json")

    def test_threshold_boundaries(self) -> None:
        stats = self.build()
        self.assertEqual(sorted(r[0] for r in self.q("SELECT id FROM titles WHERE type='movie'")), [1, 2, 8])
        self.assertEqual(stats["filtered"]["movie"], {"rating": 1, "votes": 1})
        self.assertEqual(stats["filtered"]["tv"], {"rating": 0, "votes": 0})
        stats = self.build(min_votes=0)
        self.assertEqual(sorted(r[0] for r in self.q("SELECT id FROM titles WHERE type='movie'")), [1, 2, 8, 9])
        self.assertEqual(stats["filtered"]["movie"], {"rating": 1, "votes": 0})

    def test_related_only_kept_titles(self) -> None:
        stats = self.build()
        rel = self.q("SELECT source,position,related_id,in_catalog FROM related "
                     "WHERE title_id=1 AND type='movie' ORDER BY source,position")
        # 99 outside, 7 low-rated, 1 self are gone; original positions survive
        self.assertEqual(rel, [("recommendation", 0, 2, 1), ("similar", 2, 8, 1)])
        # tv 1 -> tv 2 does not exist (only movie 2 does); tv 1 -> tv 4 kept
        self.assertEqual(self.q("SELECT title_id,related_id,position FROM related WHERE type='tv'"),
                         [(1, 4, 1)])
        self.assertEqual(self.q("SELECT COUNT(*) FROM related WHERE related_id=7 OR in_catalog!=1"), [(0,)])
        self.assertEqual(self.q("SELECT COUNT(*) FROM external_titles"), [(0,)])
        self.assertEqual(stats["related"], 5)
        self.assertEqual(stats["no_related"], {"movie": 1, "tv": 1})

    def test_low_rated_absent_from_fts(self) -> None:
        self.build()
        q = "SELECT t.title FROM titles_fts f JOIN titles t ON t.rowid=f.rowid WHERE titles_fts MATCH ?"
        for word in ("lowrated", "fewvotes", "outside"):
            self.assertEqual(self.q(q, word + "*"), [])
        self.assertEqual(self.q(q, "boundary"), [("Boundary",)])

    def test_fts(self) -> None:
        self.build()
        db = sqlite3.connect(self.out)
        q = "SELECT t.title FROM titles_fts f JOIN titles t ON t.rowid=f.rowid WHERE titles_fts MATCH ?"
        self.assertEqual(db.execute(q, ("shogun*",)).fetchall(), [("Shōgun Movie",)])
        self.assertEqual(db.execute(q, ("oppen*",)).fetchall(), [("Oppenheimer",)])
        self.assertEqual(len(db.execute(q, ("nolan",)).fetchall()), 3)
        db.execute("INSERT INTO titles_fts(titles_fts) VALUES('integrity-check')")

    def test_rowid_order(self) -> None:
        self.build()
        rows = self.q("SELECT type,popularity,id FROM titles ORDER BY rowid")
        self.assertEqual(rows, sorted(rows, key=lambda r: (r[0], -r[1], r[2])))
        self.assertEqual([r[2] for r in rows if r[0] == "movie"], [8, 1, 2])

    def test_newest_needs_no_temp_sort(self) -> None:
        self.build()
        plan = self.q("EXPLAIN QUERY PLAN SELECT id FROM titles INDEXED BY idx_titles_year "
                      "WHERE type='movie' AND vote_count>=5 AND release_date<=date('now') "
                      "ORDER BY year DESC, release_date DESC, rowid LIMIT 60")
        self.assertNotIn("TEMP B-TREE", " ".join(r[3] for r in plan))

    def test_count_mismatch_fails(self) -> None:
        dump(os.path.join(self.dir, "movies-2024.json"), "movie", [movie(5, "X")], saved=3)
        with self.assertRaises(ValueError):
            self.build()
        self.assertFalse(os.path.exists(self.out))

    def test_refuses_out_inside_input(self) -> None:
        for out in (os.path.join(self.dir, "catalog.db"), os.path.join(self.dir, "sub", "c.db")):
            with self.assertRaises(ValueError):
                bc.build(self.dir, out, workers=1)
            self.assertFalse(os.path.exists(out))
        link = os.path.join(self.tmp.name, "link")
        os.symlink(self.dir, link)
        with self.assertRaises(ValueError):
            bc.build(self.dir, os.path.join(link, "c.db"), workers=1)

    def test_inputs_unchanged(self) -> None:
        def snap() -> dict:
            out = {}
            for n in sorted(os.listdir(self.dir)):
                with open(os.path.join(self.dir, n), "rb") as f:
                    out[n] = hashlib.sha256(f.read()).hexdigest()
            return out
        before = snap()
        self.build()
        self.assertEqual(snap(), before)

    def test_failed_verify_keeps_old_output(self) -> None:
        self.build()
        with open(self.out, "rb") as f:
            old = f.read()
        self.shows = [show(1, "Bad", vote_average=1.0)]  # no shows left -> verify must fail
        self.write()
        with self.assertRaisesRegex(ValueError, "no shows"):
            self.build()
        with open(self.out, "rb") as f:
            self.assertEqual(f.read(), old)
        self.assertEqual(sorted(os.listdir(self.tmp.name)), ["catalog.db", "in"])


class VerifyTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.tmp = tempfile.TemporaryDirectory()
        d = os.path.join(cls.tmp.name, "in")
        os.mkdir(d)
        dump(os.path.join(d, "movies-2023.json"), "movie", [movie(1, "A"), movie(2, "B")])
        dump(os.path.join(d, "shows-2022.json"), "tv", [show(1, "C"), show(4, "D")])
        cls.good = os.path.join(cls.tmp.name, "good.db")
        bc.build(d, cls.good, workers=1)

    @classmethod
    def tearDownClass(cls) -> None:
        cls.tmp.cleanup()

    def tampered(self, *sql: str) -> str:
        path = os.path.join(self.tmp.name, "t.db")
        shutil.copy(self.good, path)
        db = sqlite3.connect(path)
        for s in sql:
            db.execute(s)
        db.commit()
        db.close()
        return path

    def fails(self, pattern: str, *sql: str) -> None:
        with self.assertRaisesRegex(ValueError, pattern):
            bc.verify(self.tampered(*sql), 6.0, 100)

    def test_good_db_passes(self) -> None:
        bc.verify(self.good, 6.0, 100)

    def test_rules(self) -> None:
        self.fails("below threshold", "UPDATE titles SET vote_average=5.9 WHERE id=1 AND type='movie'")
        self.fails("below threshold", "UPDATE titles SET vote_count=99 WHERE id=1 AND type='movie'")
        self.fails("related", "INSERT INTO related VALUES(1,'movie','similar',9,555,1)")
        self.fails("related", "INSERT INTO related VALUES(555,'movie','similar',9,1,1)")
        self.fails("related", "INSERT INTO related VALUES(1,'movie','similar',9,1,1)")
        self.fails("related", "INSERT INTO related VALUES(1,'movie','similar',9,2,0)")
        self.fails("related", "INSERT INTO related VALUES(1,'movie','similar',9,4,1)")  # movie 4 absent
        self.fails("title_genres", "INSERT INTO title_genres VALUES('movie',18,555)")
        self.fails("external_titles", "INSERT INTO external_titles(id,type,title) VALUES(9,'movie','x')")
        self.fails("fts", "UPDATE titles SET title='zzz' WHERE id=1 AND type='movie'")
        self.fails("user_version", "PRAGMA user_version=2")
        self.fails("no movies", "DELETE FROM titles WHERE type='movie'", "DELETE FROM title_genres WHERE type='movie'",
                   "DELETE FROM related WHERE type='movie'", "INSERT INTO titles_fts(titles_fts) VALUES('rebuild')")
        self.fails("no shows", "DELETE FROM titles WHERE type='tv'", "DELETE FROM title_genres WHERE type='tv'",
                   "DELETE FROM related WHERE type='tv'", "INSERT INTO titles_fts(titles_fts) VALUES('rebuild')")

    def test_corrupt_file(self) -> None:
        path = self.tampered()
        size = os.path.getsize(path)
        with open(path, "r+b") as f:
            f.seek(size // 2)
            f.write(b"\xff" * 4096)
        with self.assertRaises(ValueError):
            bc.verify(path, 6.0, 100)


if __name__ == "__main__":
    unittest.main()
