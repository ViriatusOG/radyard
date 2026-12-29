# `radyard.restore.filesystem`

Opt-in filesystem adapters for the restore domain. This package does not change the versioned
`RestoreService` or `BackupService` contracts and does not make the original volatile `Runtime`
durable.

- `FilesystemJournal(path)` implements the internal `RestoreJournal` and public `RestoreInitializer` boundaries. It stores a
  versioned, BLAKE3-checksummed JSON envelope containing the complete internal restore state,
  including database images. `migrate` verifies an existing journal or initializes a missing one;
  `load` returns fresh state only when the file is absent and rejects corrupt/unreadable state.
  Writes use `std.sys.Fs.write`, which is atomic with fsync on `SystemFs`.
- `FilesystemArtifacts(root)` implements `ArtifactStore`. Snapshot artifacts are deleted below
  `root/snapshots/<id>`; installed build and plugin paths must be safe absolute paths. Filesystem
  failures map to the existing typed `ArtifactFailed` error.

The journal is a filesystem implementation, not a SQL migration runner. The SQL files under
`runtime/migrations` remain available for a future SQL journal adapter. Native SQLite
Native SQLite `restore_image` is provided separately by `radyard.restore.sqlite`; this package only
provides journal and artifact adapters. No live hardware or external participant behavior is claimed.

`RestoreInitializer.initialize()` performs migrate, load, interrupted-operation recovery, and save
before an application provides `DurableRuntime`. Tests cover fresh data directories, reopen,
checksum/tamper rejection, interrupted recovery, and typed initialization failures.
