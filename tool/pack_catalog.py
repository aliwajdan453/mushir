#!/usr/bin/env python3
"""Split catalog.db into 8 MB asset parts plus manifest.json.

usage: tool/pack_catalog.py [catalog.db] [out_dir]
The version is the sha256 of the whole file, so any rebuild reinstalls.
"""
import hashlib
import json
import pathlib
import sys

PART = 8 * 1024 * 1024
src = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else "catalog.db")
out = pathlib.Path(sys.argv[2] if len(sys.argv) > 2 else "assets/catalog")

out.mkdir(parents=True, exist_ok=True)
for old in out.glob("part-*.bin"):
    old.unlink()

sha = hashlib.sha256()
total = 0
parts = 0
with src.open("rb") as f:
    while chunk := f.read(PART):
        sha.update(chunk)
        total += len(chunk)
        (out / f"part-{parts:03d}.bin").write_bytes(chunk)
        parts += 1

manifest = {"version": sha.hexdigest(), "bytes": total, "parts": parts}
(out / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n")
print(f"{src}: {total} bytes -> {parts} parts, version {manifest['version'][:12]}")
