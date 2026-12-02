-- Query-planning ledger; separate from the derived pool.
CREATE TABLE IF NOT EXISTS recall_requests(
        request_key TEXT PRIMARY KEY, input_hash TEXT NOT NULL, scope TEXT NOT NULL,
        status TEXT NOT NULL, created_at REAL NOT NULL, plan TEXT, usage TEXT,
        elapsed_ms INTEGER, result_count INTEGER, error_code TEXT);
        CREATE INDEX IF NOT EXISTS recall_requests_time ON recall_requests(created_at);
