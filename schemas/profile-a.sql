-- SQLite-source profile extensions. Apply after pool.sql.
PRAGMA foreign_keys=ON;

CREATE TABLE IF NOT EXISTS narrative_events (
  id INTEGER PRIMARY KEY,
  event_key TEXT NOT NULL UNIQUE,
  title TEXT NOT NULL,
  content TEXT NOT NULL,
  range_start TEXT,
  range_end TEXT,
  status TEXT NOT NULL CHECK(status IN ('active','closed')) DEFAULT 'active',
  importance INTEGER NOT NULL DEFAULT 5 CHECK(importance BETWEEN 1 AND 10),
  created_at TEXT NOT NULL,
  content_updated_at TEXT NOT NULL,
  last_linked_at TEXT NOT NULL,
  closed_at TEXT,
  metadata_json TEXT NOT NULL DEFAULT '{}'
);

CREATE TABLE IF NOT EXISTS narrative_event_members (
  event_id INTEGER NOT NULL REFERENCES narrative_events(id) ON DELETE CASCADE,
  member_kind TEXT NOT NULL CHECK(member_kind IN ('episode','legacy_memory')),
  member_key TEXT NOT NULL,
  member_ts TEXT,
  ordinal INTEGER NOT NULL,
  linked_at TEXT NOT NULL,
  PRIMARY KEY(event_id, member_kind, member_key)
);

CREATE INDEX IF NOT EXISTS narrative_event_members_source_idx
  ON narrative_event_members(member_kind, member_key);
CREATE INDEX IF NOT EXISTS narrative_events_status_idx
  ON narrative_events(status, range_end, content_updated_at);

CREATE TABLE IF NOT EXISTS narrative_event_revisions (
  id INTEGER PRIMARY KEY,
  event_id INTEGER NOT NULL REFERENCES narrative_events(id) ON DELETE CASCADE,
  title TEXT NOT NULL,
  content TEXT NOT NULL,
  range_start TEXT,
  range_end TEXT,
  status TEXT NOT NULL,
  importance INTEGER NOT NULL,
  replaced_at TEXT NOT NULL,
  reason TEXT NOT NULL DEFAULT ''
);

CREATE TABLE IF NOT EXISTS narrative_event_audit (
  id INTEGER PRIMARY KEY,
  event_id INTEGER REFERENCES narrative_events(id) ON DELETE SET NULL,
  event_key TEXT NOT NULL,
  action TEXT NOT NULL,
  detail_json TEXT NOT NULL DEFAULT '{}',
  created_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS episode_summary_cache (
 episode_key TEXT NOT NULL, content_hash TEXT NOT NULL, summary TEXT NOT NULL,
 provider TEXT NOT NULL, model TEXT NOT NULL, generated_at TEXT NOT NULL,
 PRIMARY KEY(episode_key,content_hash));
CREATE TABLE IF NOT EXISTS episode_summary_requests (
 episode_key TEXT NOT NULL, content_hash TEXT NOT NULL, status TEXT NOT NULL,
 model TEXT NOT NULL, day TEXT NOT NULL, attempted_at TEXT NOT NULL,
 completed_at TEXT, error_code TEXT, usage_json TEXT,
 PRIMARY KEY(episode_key,content_hash));
CREATE INDEX IF NOT EXISTS episode_summary_requests_day ON episode_summary_requests(day);
