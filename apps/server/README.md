# `radyard.server`

Live composition root for the Option B web shell. It provides the auth runtime, argon2 password service,
clock/random services, engine, monitor, restore, gateway, plugin, and update runtimes, app façade adapter,
and web HTTP runtime. The server
listens on `http://127.0.0.1:8080`; TLS is expected to be terminated by a reverse proxy.

Startup executes the independent `apps/preflight/preflight-bin` program root, whose main calls
`radyard.preflight.run_checks()` and prints every check. Its exit status is the `web_start_allowed`
gate: host failures return server exit code 2, while GPU-only failures are printed and allow the web
process to start. Set `RADYARD_PREFLIGHT_BIN` when the binary is installed outside the repository
root. Blood 0.0.26 requires this separate root because a depended-on package cannot provide
`std.sys.Host` in its `main`. The live engine transport uses `RADIANCE_URL` (default
`http://127.0.0.1:8000`) and the monitor/sysfs adapters use host filesystem capabilities. Dashboard
status is `Simulated` whenever either composed service is simulated. Phase 6 composes the gateway,
plugin, and update runtimes behind the same app façade. Their views report operation and persistence
labels explicitly; fake compositions report `Simulated` and `Volatile`, never live data.

Phase 8 composes the restore runtime's `BackupService` behind the app façade. Portable backup export, inspect,
and import DTOs cross the façade with typed errors. The backup view distinguishes simulated, volatile,
unimplemented, and unsupported states; the live composition still uses `UnsupportedRestoreAdapters`, so a
missing host adapter produces an explicit failure rather than a fabricated archive or restore.

The restore package also contains opt-in `DurableRuntime` and filesystem journal/artifact adapters. The server
deliberately keeps its volatile root because Blood 0.0.26 does not permit this app to name the internal
`RestoreJournal` package needed for a pre-initialization migration layer. Native `SqliteOnlineBackup.restore_image`
remains unsupported. A future durable composition must migrate before providing `DurableRuntime`, invoke
`recover()` at startup, and propagate startup failures; no durable server claim is made here.

Build with the pinned Blood 0.0.26 compiler and Clang/LLD. On a host without system argon2, supply the
existing library through `LIBRARY_PATH` and `LD_LIBRARY_PATH` (the research-local probe uses
`.research/toolchain-local/argon2/usr/lib/x86_64-linux-gnu`). No install script, sudo, Docker, Node, or npm
is required.

Auth and restore state are volatile; their persistence and durable migration status are explicit.
`UnsupportedRestoreAdapters` makes the absence of a live durable restore adapter fail mutations instead
of silently succeeding. The gateway composition uses its explicit unsupported transport/hash adapters,
the plugin composition uses `UnsupportedLive`, and `UnsupportedUpdateAdapters` makes every missing
release, artifact, platform, restore, health, and pinned-model effect fail explicitly. Models and presets
retain their existing unsupported live adapter boundaries; benchmark and harness runtimes are composed with
their own explicit unsupported live and durable adapter boundaries.
The server integration tests provide deterministic fake bundles for engine, monitor, restore, gateway,
plugin, and update composition checks without a GPU or network.

The integration tests also cover deterministic backup export, inspection, checksum-verified import, a separate
restore of the imported snapshot, typed checksum failure, and an explicitly unsupported backup view.
