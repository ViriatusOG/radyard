# `radyard.restore.api.v1`

Version 1 public contract for snapshots, rollback, retention, health gates, and injected host
capabilities. The contract version is independent of snapshot `schema_version = 1` and app semver.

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

`SnapshotParticipant` and `HealthGateParticipant` are individual provider contracts. The
composition root aggregates them through `SnapshotParticipantRegistry` and `HealthGateRegistry`.
`DatabaseBackup` defines `export_image`, `write_image`, `verify_image`, and `restore_image`.
`ArtifactStore` defines the retention deletion boundary. Providers depend on this API; restore
runtime never imports provider internals.

`SQLITE_EXPORT_CAP_BYTES` is the Blood 0.0.26 `export_bytes` limit of 134,217,728 bytes (128 MiB).
