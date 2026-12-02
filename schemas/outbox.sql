-- App-owned outbox / capsule tables; separate from the derived pool.
CREATE TABLE IF NOT EXISTS memory_outbox(
            id TEXT PRIMARY KEY, digest TEXT NOT NULL UNIQUE, conversation TEXT NOT NULL,
            source_message TEXT NOT NULL, payload TEXT NOT NULL, state TEXT NOT NULL,
            attempts INTEGER NOT NULL DEFAULT 0, next_attempt REAL NOT NULL DEFAULT 0,
            bucket TEXT, error TEXT, created TEXT NOT NULL, updated TEXT NOT NULL);
        CREATE TABLE IF NOT EXISTS memory_outbox_calls(call TEXT PRIMARY KEY, id TEXT NOT NULL, payload TEXT NOT NULL);
        CREATE TABLE IF NOT EXISTS handoff_capsules(id TEXT PRIMARY KEY, body TEXT NOT NULL, created TEXT NOT NULL);
