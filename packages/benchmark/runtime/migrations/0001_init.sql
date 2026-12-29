-- Phase 1 schema placeholder; no application migration has been applied.
CREATE TABLE IF NOT EXISTS benchmark_schema_migrations (
    version INTEGER PRIMARY KEY,
    applied_at TEXT NOT NULL
);
