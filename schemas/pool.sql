-- Shared pool DDL. Empty structure only; no database export.
PRAGMA journal_mode=WAL;
PRAGMA synchronous=NORMAL;
PRAGMA foreign_keys=ON;

CREATE TABLE IF NOT EXISTS pool_meta (
  key TEXT PRIMARY KEY,
  value TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS sources (
  id INTEGER PRIMARY KEY,
  kind TEXT NOT NULL,
  path TEXT NOT NULL,
  size_bytes INTEGER NOT NULL,
  mtime_ns INTEGER NOT NULL,
  imported_at TEXT NOT NULL,
  UNIQUE(kind, path)
);

CREATE TABLE IF NOT EXISTS messages (
  id INTEGER PRIMARY KEY,
  source_kind TEXT NOT NULL,
  source_path TEXT NOT NULL,
  source_record_id TEXT,
  conversation_id TEXT,
  parent_id TEXT,
  turn_id TEXT,
  role TEXT NOT NULL,
  text TEXT NOT NULL,
  ts TEXT,
  dedupe_key TEXT NOT NULL UNIQUE,
  metadata_json TEXT NOT NULL DEFAULT '{}'
);

CREATE INDEX IF NOT EXISTS messages_conversation_idx
  ON messages(conversation_id, ts);
CREATE INDEX IF NOT EXISTS messages_ts_idx ON messages(ts);
CREATE INDEX IF NOT EXISTS messages_role_idx ON messages(role);

CREATE TABLE IF NOT EXISTS legacy_memories (
  id INTEGER PRIMARY KEY,
  bucket_id TEXT NOT NULL UNIQUE,
  source_path TEXT NOT NULL,
  memory_type TEXT,
  name TEXT,
  content TEXT NOT NULL,
  created TEXT,
  last_active TEXT,
  importance INTEGER,
  domain_json TEXT NOT NULL DEFAULT '[]',
  tags_json TEXT NOT NULL DEFAULT '[]',
  valence REAL,
  arousal REAL,
  pinned INTEGER NOT NULL DEFAULT 0,
  protected INTEGER NOT NULL DEFAULT 0,
  resolved INTEGER NOT NULL DEFAULT 0,
  digested INTEGER NOT NULL DEFAULT 0,
  content_hash TEXT NOT NULL,
  metadata_json TEXT NOT NULL DEFAULT '{}'
);

CREATE INDEX IF NOT EXISTS legacy_created_idx ON legacy_memories(created);
CREATE INDEX IF NOT EXISTS legacy_type_idx ON legacy_memories(memory_type);
CREATE INDEX IF NOT EXISTS legacy_importance_idx ON legacy_memories(importance);

CREATE TABLE IF NOT EXISTS import_runs (
  id INTEGER PRIMARY KEY,
  started_at TEXT NOT NULL,
  finished_at TEXT,
  messages_seen INTEGER NOT NULL DEFAULT 0,
  messages_inserted INTEGER NOT NULL DEFAULT 0,
  memories_seen INTEGER NOT NULL DEFAULT 0,
  memories_inserted INTEGER NOT NULL DEFAULT 0,
  errors INTEGER NOT NULL DEFAULT 0
);

CREATE TABLE IF NOT EXISTS sanitization_events (
  id INTEGER PRIMARY KEY,
  source_path TEXT NOT NULL,
  source_record_id TEXT NOT NULL,
  reasons_json TEXT NOT NULL,
  original_hash TEXT NOT NULL,
  kept_hash TEXT NOT NULL,
  removed_chars INTEGER NOT NULL,
  created_at TEXT NOT NULL,
  UNIQUE(source_path, source_record_id, original_hash)
);

CREATE TABLE IF NOT EXISTS episodes (
  id INTEGER PRIMARY KEY,
  episode_key TEXT NOT NULL UNIQUE,
  source_kind TEXT NOT NULL,
  conversation_id TEXT NOT NULL,
  start_ts TEXT,
  end_ts TEXT,
  message_count INTEGER NOT NULL,
  char_count INTEGER NOT NULL,
  content TEXT NOT NULL,
  summary TEXT,
  created_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS episode_messages (
  episode_id INTEGER NOT NULL REFERENCES episodes(id) ON DELETE CASCADE,
  message_id INTEGER NOT NULL REFERENCES messages(id) ON DELETE CASCADE,
  ordinal INTEGER NOT NULL,
  PRIMARY KEY(episode_id, message_id)
);

CREATE INDEX IF NOT EXISTS episodes_conversation_idx
  ON episodes(source_kind, conversation_id, start_ts);
CREATE INDEX IF NOT EXISTS episodes_time_idx ON episodes(start_ts, end_ts);

CREATE TABLE IF NOT EXISTS important_events (
  id INTEGER PRIMARY KEY,
  event_key TEXT NOT NULL UNIQUE,
  source_message_id INTEGER NOT NULL REFERENCES messages(id) ON DELETE CASCADE,
  source_kind TEXT NOT NULL,
  conversation_id TEXT,
  event_ts TEXT,
  category TEXT NOT NULL,
  cue TEXT NOT NULL,
  importance INTEGER NOT NULL,
  status TEXT NOT NULL CHECK(status IN ('candidate','active','dismissed')),
  content TEXT NOT NULL,
  created_at TEXT NOT NULL
);

CREATE INDEX IF NOT EXISTS important_events_status_idx
  ON important_events(status, event_ts);
