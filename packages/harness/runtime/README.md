# `radyard.harness`

Volatile harness domain runtime. `Runtime` implements `HarnessService` and the restore
`SnapshotParticipant` contract. Host CLI, network, config, filesystem, clock, and gateway effects
are injected through `needs`; no real harness, network, filesystem, or durable store is required or
claimed by the default composition.

## Behavior

- Releases are checksum-checked and installed into versioned directories with pinned runtime
  metadata. An injected filesystem symlink selects the active version.
- Self-update is disabled in both built-in manifests. Updates are staged beside the active version,
  configured with a per-harness model-scoped gateway key, and health checked through the gateway,
  including a real tool-call request, before activation. Failed candidates are discarded.
- Profiles and plugins use versioned lockfiles. Compatibility is retained as `Unknown` when metadata
  cannot determine it. microPi compiled extensions are marked as requiring a rebuild.
- Snapshots capture one harness for scoped restore or a group for the restore participant registry.
  Restore preserves newer sessions/user data and copies incompatible data with warnings.

## Explicit limitations

`live_status()` and `durable_status()` return `Unimplemented`; `persistence()` returns `Volatile`.
`migrate()` fails with `PersistenceUnsupported`. `UnsupportedLive` supplies fail-closed host layers.
The SQL in `migrations/0001_init.sql` is a future harness-owned schema, not an applied migration.
No install script, sudo operation, or real data deletion is performed by this runtime; candidate
discard and incompatible-data copy are injected filesystem effects.
