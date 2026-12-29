# `radyard.core`

The public `radyard.core.runtime.Runtime` layer implements `CoreApi`, `Config`, `Logger`,
`EventBus`, and `JobQueue` using fresh mutex-backed in-memory state. It declares `caps: []` and
does not claim filesystem, database, network, clock, or other host capabilities.

`CoreApi.status()` returns `Ready` for these in-memory operations. `CoreApi.durable_status()`
returns `Unimplemented`, and `CoreApi.migrate()` fails with `CoreError.Unsupported`; this makes the
lack of a live durable adapter explicit. The SQL in `migrations/0001_init.sql` defines core-owned
tables for a future database adapter, but this phase does not apply or execute that migration.

The shared state machine is in `radyard.core.internal`; the fake layer uses the same contract and
state transitions with independent state. No other module's tables or runtime are imported.
