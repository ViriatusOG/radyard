-- Models-owned schema version 1. The volatile runtime does not apply this file by itself.
CREATE TABLE IF NOT EXISTS models_schema_migrations (
    version INTEGER PRIMARY KEY,
    applied_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS models_sources (
    repo_id TEXT PRIMARY KEY,
    licence TEXT NOT NULL,
    gated INTEGER NOT NULL CHECK (gated IN (0, 1)),
    updated_at_ns INTEGER NOT NULL
);

CREATE TABLE IF NOT EXISTS models_revisions (
    repo_id TEXT NOT NULL,
    revision_commit TEXT NOT NULL,
    architecture TEXT,
    size_bytes INTEGER NOT NULL,
    PRIMARY KEY (repo_id, revision_commit),
    FOREIGN KEY (repo_id) REFERENCES models_sources(repo_id)
);

CREATE TABLE IF NOT EXISTS models_files (
    repo_id TEXT NOT NULL,
    revision_commit TEXT NOT NULL,
    file_path TEXT NOT NULL,
    size_bytes INTEGER NOT NULL,
    format TEXT NOT NULL,
    checksum TEXT,
    checksum_algorithm TEXT,
    PRIMARY KEY (repo_id, revision_commit, file_path),
    FOREIGN KEY (repo_id, revision_commit) REFERENCES models_revisions(repo_id, revision_commit)
);

CREATE TABLE IF NOT EXISTS models_downloads (
    id INTEGER PRIMARY KEY,
    repo_id TEXT NOT NULL,
    revision_commit TEXT NOT NULL,
    file_path TEXT NOT NULL,
    status TEXT NOT NULL,
    downloaded_bytes INTEGER NOT NULL,
    total_bytes INTEGER NOT NULL,
    expected_checksum TEXT NOT NULL,
    checksum_algorithm TEXT NOT NULL,
    checksum TEXT,
    error TEXT,
    token_scope TEXT NOT NULL,
    token_user_id INTEGER,
    updated_at_ns INTEGER NOT NULL,
    FOREIGN KEY (repo_id, revision_commit, file_path)
        REFERENCES models_files(repo_id, revision_commit, file_path)
);

CREATE TABLE IF NOT EXISTS models_tokens (
    token_key TEXT PRIMARY KEY,
    scope TEXT NOT NULL,
    user_id INTEGER,
    ciphertext TEXT NOT NULL,
    updated_at_ns INTEGER NOT NULL
);

CREATE TABLE IF NOT EXISTS models_token_audit (
    id INTEGER PRIMARY KEY,
    token_key TEXT NOT NULL,
    action TEXT NOT NULL,
    at_ns INTEGER NOT NULL
);

CREATE INDEX IF NOT EXISTS models_downloads_status
    ON models_downloads(status);
