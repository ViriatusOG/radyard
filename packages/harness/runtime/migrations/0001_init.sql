-- Harness-owned schema for a future durable adapter. No migration is applied by the volatile runtime.
CREATE TABLE IF NOT EXISTS harness_schema_migrations (
    version INTEGER PRIMARY KEY,
    applied_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS harness_adapters (
    harness_id TEXT PRIMARY KEY,
    adapter_version TEXT NOT NULL,
    manifest_json TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS harness_installations (
    id INTEGER PRIMARY KEY,
    harness_id TEXT NOT NULL,
    adapter_version TEXT NOT NULL,
    version TEXT NOT NULL,
    revision TEXT NOT NULL,
    runtime_json TEXT NOT NULL,
    install_dir TEXT NOT NULL,
    active_symlink TEXT NOT NULL,
    status TEXT NOT NULL,
    self_updatedisabled INTEGER NOT NULL,
    config_path TEXT NOT NULL,
    lockfile_path TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS harness_plugins (
    harness_id TEXT NOT NULL,
    installation_id INTEGER NOT NULL,
    profile TEXT NOT NULL,
    name TEXT NOT NULL,
    version TEXT NOT NULL,
    revision TEXT NOT NULL,
    compatibility_status TEXT NOT NULL,
    compatibility_reason TEXT NOT NULL,
    lockfile_version INTEGER NOT NULL,
    lockfile_path TEXT NOT NULL,
    requires_rebuild INTEGER NOT NULL
);

CREATE TABLE IF NOT EXISTS harness_profiles (
    harness_id TEXT NOT NULL,
    installation_id INTEGER NOT NULL,
    profile TEXT NOT NULL,
    lockfile_version INTEGER NOT NULL,
    lockfile_path TEXT NOT NULL,
    config_json TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS harness_snapshots (
    id INTEGER PRIMARY KEY,
    harness_id TEXT NOT NULL,
    adapter_version TEXT NOT NULL,
    snapshot_json TEXT NOT NULL,
    created_at_ns INTEGER NOT NULL
);

CREATE TABLE IF NOT EXISTS harness_data (
    id INTEGER PRIMARY KEY,
    harness_id TEXT NOT NULL,
    kind TEXT NOT NULL,
    version TEXT NOT NULL,
    created_at_ns INTEGER NOT NULL,
    compatible INTEGER NOT NULL,
    content TEXT NOT NULL
);
