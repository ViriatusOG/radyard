# `radyard.plugins`

Volatile domain runtime for the version 1 plugin contract. It owns plugin state transitions but does not
claim a live native or durable adapter.

## Composition

`Runtime` needs `NativePluginHost` and `RadInfoPlugins`. Tests and applications provide deterministic or
live implementations of those narrow services. `UnsupportedLive` bundles `Runtime` with explicit unsupported
native-host and rad-info layers, so an unconfigured host fails with `PluginError.Unsupported` rather than
reporting a false success. `status()` is `Unimplemented`, `persistence()` is `Volatile`, and
`durable_status()` is `Unimplemented`; `migrate()` fails with `PersistenceUnsupported`.

The runtime performs source trust, admin, checksum, path, release-selection, and compatibility checks before
recording a host result. Each installation gets its own source/version directory. Activation prepends that
directory to the existing `RADIANCE_HOME`; it does not write into the installed Radiance prefix.

`migrations/0001_init.sql` defines plugin-owned tables for a future durable adapter. It is not applied by this
runtime. No SQL database, install script, sudo operation, deletion, GPU, or internet access is required by the
tests. Cache and database locations are explicit external paths in `PluginPaths`.

## Limitations

There is no live Git/Forgejo downloader, native CMake builder, SHA-256 host implementation, rad-info process
adapter, SQLite store, restore participant, health gate, or automatic rollback in this phase. Those adapters
must be composed and verified before the runtime can report `Ready` or `Durable`.
