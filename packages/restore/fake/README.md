# `radyard.restore.fake`

Deterministic in-memory implementations for contract and no-GPU/no-internet tests. `Fake` is a
complete fake host; `FakeService` can be combined with individual fault layers. `BusyBackup`,
`TooLargeBackup`, `TransactionBackup`, and `UnsupportedBackup` make adapter failures explicit.
`FakeArtifacts` records deletions through `ArtifactControl`; health-gate fakes include successful,
failing, and selective-target behavior. All fake state is volatile and `durable_status` remains
`.Unimplemented`.

Backup tests cover portable export/inspect/import/restore round trips, whole-archive and entry
checksum failures, format-version and unsafe-path rejection, and unsupported adapter errors. All
archive data and fake host state are deterministic and in memory.
