# `radyard.restore.sqlite`

Native `sql.sqlite` backup adapter for the restore contract. It exports committed WAL state through
`Sqlite.export_bytes`, retries only contention with bounded backoff, rejects the 128 MiB cap, and
reopens images through `OpenBytes` and file-backed `Open` with integrity checks.

`restore_image(path)` treats `path` as the saved standalone image source and the currently composed
`sql.sqlite.Sqlite` pool as the destination. With a file-backed `Open` that provides `restore_bytes`,
it validates and restores the image through the native connection-replacing path, then checks the
active database with `integrity_check`. The implementation does not raw-copy a live WAL main file or
claim SQLite's online backup API. Configured WAL readers return `Busy`; in-memory and older SQLite
layers retain the explicit `BackupError.Unsupported` result.

The package declares `bsqlite` directly with `allow_ffi: true`; the root lock retains the pinned
`bsqlite`, `sql`, and `sql.sqlite` entries and `workspace.blood` needs no grant. The pinned source
must include the restore API for native restore; older pins continue to report unsupported.
