CREATE TABLE cache_entries (
    name TEXT PRIMARY KEY NOT NULL,
    value TEXT NOT NULL,
    expires_at INTEGER NOT NULL
);
CREATE INDEX cache_expiry ON cache_entries(expires_at);
CREATE TABLE rate_limits (
    name TEXT PRIMARY KEY NOT NULL,
    hits INTEGER NOT NULL,
    expires_at INTEGER NOT NULL
);
