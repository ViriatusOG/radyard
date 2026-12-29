-- Updates owns this schema. The current runtime is volatile; a durable adapter must apply it explicitly.
CREATE TABLE IF NOT EXISTS updates_schema_migrations (
    version INTEGER PRIMARY KEY,
    applied_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS update_sources (
    channel_id TEXT PRIMARY KEY,
    kind TEXT NOT NULL,
    name TEXT NOT NULL,
    repository_url TEXT NOT NULL,
    configured INTEGER NOT NULL,
    enabled INTEGER NOT NULL,
    has_tagged_release INTEGER NOT NULL,
    manual_approval INTEGER NOT NULL,
    schedule_enabled INTEGER NOT NULL,
    schedule_interval_seconds INTEGER NOT NULL,
    last_source_change_ns INTEGER,
    last_checked_at_ns INTEGER
);

CREATE TABLE IF NOT EXISTS update_candidates (
    id INTEGER PRIMARY KEY,
    channel_id TEXT NOT NULL,
    kind TEXT NOT NULL,
    name TEXT NOT NULL,
    current_version TEXT NOT NULL,
    release_json TEXT NOT NULL,
    status TEXT NOT NULL,
    approval_required INTEGER NOT NULL,
    approved INTEGER NOT NULL,
    blocked_reason TEXT,
    warnings_json TEXT NOT NULL,
    install_prefix TEXT NOT NULL,
    component_releases_json TEXT NOT NULL,
    run_id INTEGER
);

CREATE TABLE IF NOT EXISTS update_runs (
    id INTEGER PRIMARY KEY,
    candidate_id INTEGER NOT NULL,
    channel_id TEXT NOT NULL,
    status TEXT NOT NULL,
    snapshot_id INTEGER,
    previous_version TEXT NOT NULL,
    target_version TEXT NOT NULL,
    install_prefix TEXT NOT NULL,
    artifact_paths_json TEXT NOT NULL,
    health_json TEXT NOT NULL,
    error TEXT,
    created_at_ns INTEGER NOT NULL,
    updated_at_ns INTEGER NOT NULL
);

CREATE INDEX IF NOT EXISTS update_candidates_channel_idx
    ON update_candidates(channel_id, id);
CREATE INDEX IF NOT EXISTS update_runs_candidate_idx
    ON update_runs(candidate_id, id);

INSERT OR IGNORE INTO updates_schema_migrations(version, applied_at)
VALUES (1, CURRENT_TIMESTAMP);
