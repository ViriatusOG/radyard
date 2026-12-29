# `radyard.restore.api.v1`

Version 1 public contract for snapshots, rollback, retention, health gates, portable backup
export/import, and injected host capabilities. The contract version is independent of snapshot
`schema_version = 1`, backup `format_version = 1`, and app semver.

## Main service signatures

```text
RestoreService.status() -> OperationStatus
RestoreService.persistence() -> PersistenceStatus
RestoreService.durable_status() -> OperationStatus
RestoreService.migrate() fails { RestoreError }
RestoreService.create_snapshot(SnapshotRequest) -> Snapshot fails { RestoreError }
RestoreService.list_snapshots() -> Vec<Snapshot>
RestoreService.get_snapshot(u64) -> Snapshot fails { RestoreError }
RestoreService.mark_last_known_good(u64) -> Snapshot fails { RestoreError }
RestoreService.restore(u64) -> RestoreResult fails { RestoreError }
RestoreService.rollback() -> RestoreResult fails { RestoreError }
RestoreService.recover() -> Vec<RestoreOperation>
RestoreService.list_operations() -> Vec<RestoreOperation>
RestoreService.apply_retention(RetentionPolicy) -> RetentionResult fails { RestoreError }
RestoreService.health_gate(u64) -> HealthReport fails { RestoreError }
```

## Durable initialization service

```text
RestoreInitializer.initialize() -> Vec<RestoreOperation> fails { RestoreError }
```

Applications call `RestoreInitializer.initialize()` before providing `DurableRuntime`. The filesystem implementation migrates, loads, recovers, and saves the journal in that order. The complete fake host provides an explicit unsupported implementation that returns `PersistenceUnsupported`; existing `RestoreService` and `BackupService` signatures are unchanged.

## Portable backup service

```text
BackupService.export_backup(u64) -> BackupExport fails { RestoreError }
BackupService.inspect_backup([u8]) -> BackupMetadata fails { RestoreError }
BackupService.import_backup(BackupImportRequest) -> BackupImportResult fails { RestoreError }
```

The version 1 JSON envelope contains `database.sqlite` and `fragments.json` entries. Every entry
has a relative safe path and a BLAKE3 hexadecimal checksum; the complete encoded archive also has
a checksum. Import verifies the format, metadata, entry checksums, fragment payload, and saved
standalone image source path before publishing a snapshot. The resulting snapshot uses the existing
`RestoreService.restore(snapshot_id)` workflow.

`BACKUP_ARCHIVE_CAP_BYTES` is 134,217,728 bytes. The original `Runtime` and fake remain volatile;
no live filesystem or durable archive adapter is implied by those implementations. An opt-in
`DurableRuntime` can report durable persistence only when composed with an internal journal adapter and initialized through the public boundary.

`SnapshotParticipant` and `HealthGateParticipant` are individual provider contracts. The
composition root aggregates them through `SnapshotParticipantRegistry` and `HealthGateRegistry`.
`DatabaseBackup` defines `export_image`, `write_image`, `verify_image`, and `restore_image`.
`ArtifactStore` defines the retention deletion boundary. Providers depend on this API; restore
runtime never imports provider internals.

`SQLITE_EXPORT_CAP_BYTES` is the native SQLite export limit of 134,217,728 bytes (128 MiB).

## Saved image and native SQLite restore

`SnapshotRequest.database_path`, `SnapshotManifest.database_path`, and `BackupImportRequest.database_path`
name an absolute saved standalone image source. They do not name the live WAL main file. The composed
`sql.sqlite.Sqlite` pool is the restore destination. `SqliteOnlineBackup.restore_image(path)` reads that
saved image and uses the native connection-replacing `restore_bytes` operation followed by
`integrity_check`; it never raw-copies the live WAL main file.

Native restore requires the real lockfile and adapter source pin `503fdf0a4da293164a253af5737c35bdd399e58b`.
File-backed pools without configured WAL readers can restore. Configured readers return `BackupError.Busy`;
in-memory and older SQLite layers retain explicit `BackupError.Unsupported` behavior.
