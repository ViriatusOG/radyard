-- Owned presets schema for a future durable adapter. Not applied by the volatile runtime.
CREATE TABLE IF NOT EXISTS presets_schema_migrations (
    version INTEGER PRIMARY KEY,
    applied_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS preset_definitions (
    model TEXT NOT NULL,
    name TEXT NOT NULL,
    current_version INTEGER NOT NULL,
    source TEXT NOT NULL,
    PRIMARY KEY (model, name)
);

CREATE TABLE IF NOT EXISTS preset_versions (
    model TEXT NOT NULL,
    name TEXT NOT NULL,
    version INTEGER NOT NULL,
    settings_json TEXT NOT NULL,
    source TEXT NOT NULL,
    PRIMARY KEY (model, name, version)
);

CREATE TABLE IF NOT EXISTS preset_history (
    model TEXT NOT NULL,
    name TEXT NOT NULL,
    version INTEGER NOT NULL,
    event TEXT NOT NULL,
    PRIMARY KEY (model, name, version, event)
);

CREATE TABLE IF NOT EXISTS preset_yaml (
    model TEXT NOT NULL,
    name TEXT NOT NULL,
    version INTEGER NOT NULL,
    raw_yaml TEXT NOT NULL,
    PRIMARY KEY (model, name, version)
);

CREATE INDEX IF NOT EXISTS preset_versions_lookup
    ON preset_versions (model, name, version);
CREATE INDEX IF NOT EXISTS preset_yaml_lookup
    ON preset_yaml (model, name, version);
