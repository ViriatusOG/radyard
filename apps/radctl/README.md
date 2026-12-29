# `radyard.radctl`

Standalone SSH administration CLI for the public restore contract. It does not
start or depend on the web application.

## Usage

```text
radctl [--simulated] restore SNAPSHOT_ID
radctl [--simulated] snapshot [OPTIONS] DATABASE_PATH
radctl [--simulated] snapshots
radctl [--simulated] status
radctl [--simulated] rollback
radctl [--simulated] health SNAPSHOT_ID
radctl [--simulated] backup export SNAPSHOT_ID OUTPUT_PATH
radctl [--simulated] backup inspect BACKUP_PATH
radctl [--simulated] backup import BACKUP_PATH DATABASE_PATH [--checksum CHECKSUM]
radctl --help
```

Run `radctl snapshot --help` for the required snapshot metadata options. The
default composition root uses the restore runtime with explicit unsupported
participant, health-gate, database-backup, and artifact-store adapters. Thus a
snapshot request fails with a typed diagnostic instead of silently succeeding
with fake data. The runtime is volatile. Durable app selection is opt-in with
`RADYARD_RESTORE_DURABLE=1`. The
default root retains the deliberate `PersistenceUnsupported`/`Volatile`/
`Unimplemented` behavior covered by the fresh-data-directory test.

`--simulated` selects the deterministic in-memory fake root. It prints a
simulated/volatile warning and is intended for contract demonstrations and
tests, not as evidence of a live host restore.

The `backup` group uses the public `BackupService`. `backup export` writes the
portable archive to `OUTPUT_PATH`; `backup inspect` validates and prints its
metadata; and `backup import` validates and registers an archive at the absolute
`DATABASE_PATH`. The optional `--checksum` value is the expected BLAKE3
hexadecimal checksum of the complete archive. Archive validation, metadata
checks, path safety, and import verification remain in `BackupService`.
Archive file reads and writes use `std.sys.Fs`, and filesystem failures remain
typed I/O errors.

The default composition root still declares an unsupported database-backup
adapter. Consequently, a live export or import requires a composed database
adapter; the CLI does not claim to provide one. The runtime and simulated roots
are volatile, so snapshots and imported state do not survive the process.

To select durable composition, set `RADYARD_RESTORE_DURABLE=1` and optionally set
`RADYARD_RESTORE_JOURNAL` and `RADYARD_RESTORE_ARTIFACT_ROOT` to absolute paths.
Defaults are below `RADYARD_DATA_DIR`. Startup calls the public
`RestoreInitializer.initialize()` before providing `DurableRuntime` in an inner
scope, so migration and recovery happen before the runtime loads its state.
Initialization failures propagate as typed, nonzero command results. The durable
root composes filesystem journal/artifact adapters and retains explicit
unsupported participant, health-gate, and database-backup adapters. Native
`SqliteOnlineBackup.restore_image` remains unsupported in that mode.

Native SQLite restore additionally requires `RADYARD_RESTORE_SQLITE=1`. Set
`RADYARD_RESTORE_SQLITE_DATABASE` to the dedicated live pool path and
`RADYARD_RESTORE_SAVED_IMAGE` to a different saved standalone image source path;
defaults are below `RADYARD_DATA_DIR`, and identical paths are rejected. Snapshot
and import callers use the saved image path only in this native mode, while default
volatile and simulated commands retain their existing path behavior. The native
branch composes a file-backed SQL pool and restores through connection replacement
and `integrity_check`; configured WAL readers return `BackupError.Busy`. The real
lockfile and adapter source must pin Blood commit `503fdf0a4da293164a253af5737c35bdd399e58b`.

## Exit codes

- `0`: command completed successfully (including an explicitly simulated one).
- `1`: backup, restore, health, journal, or I/O operation failed; a
  non-completed restore result also exits `1`.
- `2`: command-line usage error, including invalid numeric arguments.
- `3`: an explicitly unsupported persistence or backup adapter was required.
