# `radyard.server`

Live composition root for the Option B web shell. It provides the auth runtime, argon2 password service,
clock/random services, engine, monitor, and restore runtimes, app façade adapter, and web HTTP runtime. The server
listens on `http://127.0.0.1:8080`; TLS is expected to be terminated by a reverse proxy.

Startup executes the independent `apps/preflight/preflight-bin` program root, whose main calls
`radyard.preflight.run_checks()` and prints every check. Its exit status is the `web_start_allowed`
gate: host failures return server exit code 2, while GPU-only failures are printed and allow the web
process to start. Set `RADYARD_PREFLIGHT_BIN` when the binary is installed outside the repository
root. Blood 0.0.26 requires this separate root because a depended-on package cannot provide
`std.sys.Host` in its `main`. The live engine transport uses `RADIANCE_URL` (default
`http://127.0.0.1:8000`) and the monitor/sysfs adapters use host filesystem capabilities. Dashboard
status is `Simulated` whenever either composed service is simulated; other domain views remain
explicitly `Unimplemented`.

Build with the pinned Blood 0.0.26 compiler and Clang/LLD. On a host without system argon2, supply the
existing library through `LIBRARY_PATH` and `LD_LIBRARY_PATH` (the research-local probe uses
`.research/toolchain-local/argon2/usr/lib/x86_64-linux-gnu`). No install script, sudo, Docker, Node, or npm
is required.

Auth and restore state are volatile; their persistence and durable migration status are explicit.
`UnsupportedRestoreAdapters` makes the absence of a live durable restore adapter fail mutations instead
of silently succeeding. Models, presets, gateway, updates, benchmark, and harness domain operations remain
explicitly unimplemented until their modules are composed. The server integration tests provide engine,
monitor, and restore fake bundles for deterministic, no-GPU composition checks.
