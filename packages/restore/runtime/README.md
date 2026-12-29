# `radyard.restore`

Volatile mutex-protected restore runtime. It implements the version 1 `RestoreService` using the
shared internal state machine and injected participant, health-gate, backup, and artifact services.
It also implements `BackupService` for portable export, inspection, and validated import.

## Persistence and native adapter boundary

`persistence()` returns `.Volatile`; `durable_status()` returns `.Unimplemented`; and `migrate()`
fails with `PersistenceUnsupported`. No durable success is claimed without a durable journal
adapter. `recover()` supplies the pure interrupted-operation transition for such an adapter.

The native SQLite adapter is deliberately separate in `radyard.restore.sqlite` so this runtime keeps
the capabilities granted by existing server/radctl composition roots. Compose
`radyard.restore.sqlite.SqliteOnlineBackup` as the `DatabaseBackup` implementation when the root
grant and lock entries are present.

The native adapter exports committed state with `sql.sqlite.Sqlite.export_bytes`, never raw-copies
a WAL main file, retries `Busy`/`Timeout` at most four times with bounded backoff, maps an active
transaction to `ActiveTransaction` without retrying it as contention, rejects images above 128 MiB,
and verifies every written image through `OpenBytes` and file-backed `Open` integrity checks.
`restore_image` currently returns `BackupError.Unsupported` because Blood's pool has no native
online restore-into-active-database operation yet.

Portable archives contain the captured online image and participant fragments, not raw WAL copies
or copied model/plugin files. Import writes and verifies the imported image through the injected
`DatabaseBackup`; a missing or unsupported adapter therefore remains an explicit typed failure.

## Root integration

The SQLite package declares `bsqlite` directly with `allow_ffi: true`, so no root `workspace.blood`
grant is required. `package.lock` retains the pinned `bsqlite`, `sql`, and `sql.sqlite` entries for
workspace-wide builds. A transitive-only manifest would instead require the root grant:

```text
grants: [Grant { via: ["sql.sqlite", "bsqlite"], caps: [.Clock, .Fs, .Stdio] }]
```
