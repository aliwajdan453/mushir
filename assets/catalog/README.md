# Catalog assets

The catalog files are not in this repo.

To create them, put a `catalog.db` through the pack script:

    python3 tool/pack_catalog.py path/to/catalog.db

This writes `manifest.json` and `part-NNN.bin` here.
Without them the app shows its set-up error screen.

For the schema, see docs/architecture/CATALOG.md.
