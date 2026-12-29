-- Auth-owned schema v1. This migration is not applied by the current volatile runtime.
-- All tables are private to auth; model identifiers are opaque values, not cross-module FKs.
PRAGMA foreign_keys = ON;

CREATE TABLE IF NOT EXISTS auth_schema_migrations (
    version INTEGER PRIMARY KEY,
    applied_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS auth_users (
    id INTEGER PRIMARY KEY,
    username TEXT NOT NULL UNIQUE,
    password_hash TEXT NOT NULL,
    active INTEGER NOT NULL CHECK (active IN (0, 1)),
    created_at_ns INTEGER NOT NULL
);

CREATE TABLE IF NOT EXISTS auth_roles (
    name TEXT PRIMARY KEY CHECK (name IN ('admin', 'operator', 'user', 'viewer'))
);
INSERT OR IGNORE INTO auth_roles(name) VALUES ('admin'), ('operator'), ('user'), ('viewer');

CREATE TABLE IF NOT EXISTS auth_user_roles (
    user_id INTEGER NOT NULL REFERENCES auth_users(id) ON DELETE CASCADE,
    role TEXT NOT NULL REFERENCES auth_roles(name),
    PRIMARY KEY (user_id, role)
);

CREATE TABLE IF NOT EXISTS auth_permissions (
    id INTEGER PRIMARY KEY,
    user_id INTEGER NOT NULL REFERENCES auth_users(id) ON DELETE CASCADE,
    permission TEXT NOT NULL,
    model_id TEXT
);
CREATE UNIQUE INDEX IF NOT EXISTS auth_permissions_unique_grant
    ON auth_permissions(user_id, permission, IFNULL(model_id, ''));
CREATE INDEX IF NOT EXISTS auth_permissions_user ON auth_permissions(user_id);

CREATE TABLE IF NOT EXISTS auth_sessions (
    id INTEGER PRIMARY KEY,
    user_id INTEGER NOT NULL REFERENCES auth_users(id) ON DELETE CASCADE,
    token_hash TEXT NOT NULL UNIQUE,
    csrf_hash TEXT NOT NULL,
    created_at_ns INTEGER NOT NULL,
    expires_at_ns INTEGER NOT NULL,
    revoked_at_ns INTEGER
);
CREATE INDEX IF NOT EXISTS auth_sessions_user ON auth_sessions(user_id);

CREATE TABLE IF NOT EXISTS auth_setup_tokens (
    id INTEGER PRIMARY KEY,
    token_hash TEXT NOT NULL UNIQUE,
    created_at_ns INTEGER NOT NULL,
    expires_at_ns INTEGER NOT NULL,
    consumed_at_ns INTEGER
);

CREATE TABLE IF NOT EXISTS auth_audit_log (
    id INTEGER PRIMARY KEY,
    at_ns INTEGER NOT NULL,
    actor_user_id INTEGER REFERENCES auth_users(id) ON DELETE SET NULL,
    action TEXT NOT NULL,
    detail TEXT NOT NULL
);
CREATE INDEX IF NOT EXISTS auth_audit_log_time ON auth_audit_log(at_ns);

CREATE TABLE IF NOT EXISTS auth_login_attempts (
    username TEXT PRIMARY KEY,
    failures INTEGER NOT NULL,
    window_started_ns INTEGER NOT NULL
);
