-- Schema placeholder only. Runtime persistence is explicitly Unsupported until a database
-- adapter and applied migration are implemented; no migration is silently claimed.
CREATE TABLE IF NOT EXISTS engine_schema_migrations (
    version INTEGER PRIMARY KEY,
    applied_at TEXT NOT NULL
);
