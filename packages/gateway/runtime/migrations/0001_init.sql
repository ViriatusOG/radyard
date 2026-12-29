-- Gateway-owned schema. No migration adapter is composed yet; this file is not applied by Runtime.
CREATE TABLE IF NOT EXISTS gateway_schema_migrations (
    version INTEGER PRIMARY KEY,
    applied_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS gateway_api_keys (
    id INTEGER PRIMARY KEY,
    user_id INTEGER NOT NULL,
    app_name TEXT NOT NULL,
    key_hash TEXT NOT NULL UNIQUE,
    created_at_ns INTEGER NOT NULL,
    expires_at_ns INTEGER,
    revoked_at_ns INTEGER,
    allow_all_models INTEGER NOT NULL,
    requests_per_minute INTEGER NOT NULL,
    max_concurrent INTEGER NOT NULL,
    quota_requests_per_day INTEGER NOT NULL,
    quota_tokens_per_day INTEGER NOT NULL
);

CREATE TABLE IF NOT EXISTS gateway_key_scopes (
    key_id INTEGER NOT NULL,
    model TEXT NOT NULL,
    PRIMARY KEY (key_id, model),
    FOREIGN KEY (key_id) REFERENCES gateway_api_keys(id)
);

CREATE TABLE IF NOT EXISTS gateway_quotas (
    user_id INTEGER PRIMARY KEY,
    requests_per_day INTEGER NOT NULL,
    tokens_per_day INTEGER NOT NULL
);

CREATE TABLE IF NOT EXISTS gateway_usage_records (
    id INTEGER PRIMARY KEY,
    at_ns INTEGER NOT NULL,
    key_id INTEGER NOT NULL,
    user_id INTEGER NOT NULL,
    route TEXT NOT NULL,
    model TEXT,
    request_bytes INTEGER NOT NULL,
    response_bytes INTEGER NOT NULL,
    tokens INTEGER NOT NULL,
    prompt TEXT,
    response TEXT,
    cancelled INTEGER NOT NULL
);

CREATE INDEX IF NOT EXISTS gateway_usage_key_idx ON gateway_usage_records(key_id, at_ns);
CREATE INDEX IF NOT EXISTS gateway_usage_user_idx ON gateway_usage_records(user_id, at_ns);
