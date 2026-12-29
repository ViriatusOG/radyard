-- Plugins-owned schema, migration 0001. The volatile runtime does not apply this file.
CREATE TABLE IF NOT EXISTS plugins_schema_migrations (
    version INTEGER PRIMARY KEY,
    applied_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS plugin_sources (
    source_id TEXT PRIMARY KEY,
    name TEXT NOT NULL,
    url TEXT NOT NULL,
    kind TEXT NOT NULL CHECK (kind IN ('Git', 'Forgejo')),
    revision TEXT NOT NULL,
    trusted INTEGER NOT NULL CHECK (trusted IN (0, 1))
);

CREATE TABLE IF NOT EXISTS plugin_versions (
    source_id TEXT NOT NULL,
    version TEXT NOT NULL,
    revision TEXT NOT NULL,
    radiance_version TEXT NOT NULL,
    radiance_abi INTEGER NOT NULL,
    artifact_kind TEXT NOT NULL CHECK (artifact_kind IN ('ReleaseTarball', 'SourceBuild')),
    artifact_uri TEXT NOT NULL,
    sha256 TEXT NOT NULL,
    install_dir TEXT NOT NULL,
    radiance_install_dir TEXT NOT NULL,
    radiance_home TEXT NOT NULL,
    cache_dir TEXT NOT NULL,
    database_path TEXT NOT NULL,
    PRIMARY KEY (source_id, version, revision)
);

CREATE TABLE IF NOT EXISTS plugin_installations (
    id INTEGER PRIMARY KEY,
    source_id TEXT NOT NULL,
    version TEXT NOT NULL,
    revision TEXT NOT NULL,
    artifact_kind TEXT NOT NULL,
    artifact_uri TEXT NOT NULL,
    sha256 TEXT NOT NULL,
    install_dir TEXT NOT NULL UNIQUE,
    native_libraries TEXT NOT NULL,
    radiance_install_dir TEXT NOT NULL,
    radiance_home TEXT NOT NULL,
    cache_dir TEXT NOT NULL,
    database_path TEXT NOT NULL,
    status TEXT NOT NULL CHECK (status IN ('Installed', 'Active'))
);

CREATE TABLE IF NOT EXISTS plugin_compatibility (
    installation_id INTEGER PRIMARY KEY,
    radiance_version TEXT NOT NULL,
    radiance_abi INTEGER NOT NULL,
    radiance_home TEXT NOT NULL,
    compatible INTEGER NOT NULL CHECK (compatible IN (0, 1)),
    reasons TEXT NOT NULL,
    checked_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS plugin_activation_state (
    singleton INTEGER PRIMARY KEY CHECK (singleton = 1),
    installation_id INTEGER,
    radiance_home TEXT
);
