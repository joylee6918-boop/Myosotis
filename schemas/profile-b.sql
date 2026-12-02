-- JSONL-source profile extensions. Apply after pool.sql.
CREATE TABLE IF NOT EXISTS episode_summary_cache (
  episode_key TEXT NOT NULL,
  content_hash TEXT NOT NULL,
  summary TEXT NOT NULL,
  provider TEXT NOT NULL,
  model TEXT NOT NULL,
  generated_at TEXT NOT NULL,
  PRIMARY KEY (episode_key, content_hash)
);
CREATE INDEX IF NOT EXISTS episode_summary_cache_generated_idx
  ON episode_summary_cache(generated_at);
CREATE TABLE IF NOT EXISTS episode_summary_failures (
  episode_key TEXT NOT NULL,
  content_hash TEXT NOT NULL,
  phase TEXT NOT NULL,
  error_code TEXT NOT NULL,
  attempted_at TEXT NOT NULL,
  PRIMARY KEY (episode_key, content_hash)
);

CREATE TABLE IF NOT EXISTS memory_items(id TEXT PRIMARY KEY,payload TEXT NOT NULL,updated_at TEXT NOT NULL);
CREATE TABLE IF NOT EXISTS memory_item_sources(item_id TEXT NOT NULL,message_key TEXT NOT NULL,content_hash TEXT NOT NULL,PRIMARY KEY(item_id,message_key));
CREATE TABLE IF NOT EXISTS memory_state_meta(key TEXT PRIMARY KEY,value TEXT NOT NULL);
CREATE TABLE IF NOT EXISTS memory_batches(id TEXT PRIMARY KEY,status TEXT NOT NULL,created_at TEXT NOT NULL,error TEXT,usage TEXT);
CREATE TABLE IF NOT EXISTS memory_state_audit(id INTEGER PRIMARY KEY,item_id TEXT,before_hash TEXT,after_hash TEXT,at TEXT NOT NULL);

CREATE TABLE IF NOT EXISTS ccc_deletion_tombstones (
  ts TEXT PRIMARY KEY,
  deleted_at TEXT NOT NULL
)
;
