CREATE TABLE IF NOT EXISTS monitor_schema_migrations (
    version INTEGER PRIMARY KEY,
    applied_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS monitor_samples (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    schema_version INTEGER NOT NULL,
    card_id TEXT NOT NULL,
    timestamp_ns INTEGER NOT NULL,
    kind TEXT NOT NULL,
    gpu_utilization_percent INTEGER,
    vram_used_bytes INTEGER,
    temperature_millicelsius INTEGER,
    power_microwatts INTEGER,
    tokens_per_second_milli INTEGER,
    prefill_tokens_per_second_milli INTEGER,
    active_requests INTEGER
);

CREATE INDEX IF NOT EXISTS monitor_samples_card_time
    ON monitor_samples(card_id, timestamp_ns);

CREATE TABLE IF NOT EXISTS monitor_log_positions (
    stream TEXT PRIMARY KEY,
    next_sequence INTEGER NOT NULL
);

CREATE TABLE IF NOT EXISTS monitor_events (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    stream TEXT NOT NULL,
    sequence INTEGER NOT NULL,
    timestamp_ns INTEGER NOT NULL,
    level TEXT NOT NULL,
    message TEXT NOT NULL,
    UNIQUE(stream, sequence)
);
