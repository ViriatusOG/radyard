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
with fake data. The runtime is volatile. Durable app selection is deliberately
unsupported in this checkpoint: Blood 0.0.26 does not allow the app to name the
internal `RestoreJournal` package, and `DurableRuntime` loads state before an app
can call `migrate()`. A fresh-data-directory test records the deliberate
`PersistenceUnsupported`/`Volatile`/`Unimplemented` failure mode.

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

The restore package separately provides opt-in `DurableRuntime` and filesystem
journal/artifact adapters. A future app initialization boundary must provide
`RADYARD_RESTORE_JOURNAL` and `RADYARD_RESTORE_ARTIFACT_ROOT` (or defaults below
`RADYARD_DATA_DIR`), call `RestoreJournal.migrate()` before providing
`DurableRuntime`, invoke `recover()` at startup, and propagate migration and
recovery failures. No such durable selection is claimed by this CLI today.

## Exit codes

- `0`: command completed successfully (including an explicitly simulated one).
- `1`: backup, restore, health, journal, or I/O operation failed; a
  non-completed restore result also exits `1`.
- `2`: command-line usage error, including invalid numeric arguments.
- `3`: an explicitly unsupported persistence or backup adapter was required.
