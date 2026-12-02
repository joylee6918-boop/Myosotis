-- Optional isolated vector database; not the current per-turn retrieval path.
PRAGMA journal_mode=WAL;
PRAGMA synchronous=NORMAL;
CREATE TABLE IF NOT EXISTS eval_meta (
  key TEXT PRIMARY KEY,
  value TEXT NOT NULL
);
CREATE TABLE IF NOT EXISTS semantic_vectors (
  item_kind TEXT NOT NULL CHECK(item_kind IN ('episode','legacy_memory')),
  ref_id INTEGER NOT NULL,
  source_kind TEXT NOT NULL,
  content_hash TEXT NOT NULL,
  model TEXT NOT NULL,
  dimensions INTEGER NOT NULL,
  vector BLOB NOT NULL,
  embedded_at TEXT NOT NULL,
  PRIMARY KEY(item_kind, ref_id)
);
