-- Future durable portable-backup journal. Runtime migrate remains unsupported until an adapter exists.
CREATE TABLE IF NOT EXISTS restore_backup_archives (
    snapshot_id INTEGER PRIMARY KEY,
    format_version INTEGER NOT NULL,
    metadata_json TEXT NOT NULL,
    archive_checksum TEXT NOT NULL,
    created_at_ns INTEGER NOT NULL
);

CREATE TABLE IF NOT EXISTS restore_backup_entries (
    snapshot_id INTEGER NOT NULL,
    entry_index INTEGER NOT NULL,
    path TEXT NOT NULL,
    checksum TEXT NOT NULL,
    payload_bytes INTEGER NOT NULL,
    PRIMARY KEY (snapshot_id, entry_index)
);
