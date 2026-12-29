-- Restore-owned schema for a future durable journal adapter. Runtime migrate is still unsupported.
CREATE TABLE IF NOT EXISTS restore_schema_migrations (
    version INTEGER PRIMARY KEY,
    applied_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS restore_points (
    id INTEGER PRIMARY KEY,
    schema_version INTEGER NOT NULL,
    manifest_json TEXT NOT NULL,
    status TEXT NOT NULL,
    created_at_ns INTEGER NOT NULL,
    last_known_good INTEGER NOT NULL
);

CREATE TABLE IF NOT EXISTS restore_operations (
    id INTEGER PRIMARY KEY,
    snapshot_id INTEGER NOT NULL,
    previous_snapshot_id INTEGER,
    kind TEXT NOT NULL,
    status TEXT NOT NULL,
    created_at_ns INTEGER NOT NULL
);

CREATE TABLE IF NOT EXISTS restore_artifacts (
    snapshot_id INTEGER NOT NULL,
    kind TEXT NOT NULL,
    path TEXT NOT NULL,
    revision TEXT,
    checksum TEXT,
    PRIMARY KEY (snapshot_id, kind, path)
);
