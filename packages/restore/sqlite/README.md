# `radyard.restore.sqlite`

Native `sql.sqlite` online-backup adapter for the restore contract. It exports committed WAL
state through `Sqlite.export_bytes`, retries only contention with bounded backoff, rejects the
128 MiB cap, and reopens images through `OpenBytes` and file-backed `Open` with integrity checks.
The native restore-into-active-database operation is explicitly `BackupError.Unsupported`.
The package declares `bsqlite` directly with `allow_ffi: true`; the root lock retains the pinned
`bsqlite`, `sql`, and `sql.sqlite` entries and `workspace.blood` needs no grant.
