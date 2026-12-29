# `radyard.server`

Live composition root for the Option B web shell. It provides the auth runtime, argon2 password service,
clock/random services, app façade adapter, and web HTTP runtime. The server listens on
`http://127.0.0.1:8080`; TLS is expected to be terminated by a reverse proxy.

Build with the pinned Blood 0.0.26 compiler and Clang/LLD. On a host without system argon2, supply the
existing library through `LIBRARY_PATH` and `LD_LIBRARY_PATH` (the research-local probe uses
`.research/toolchain-local/argon2/usr/lib/x86_64-linux-gnu`). No install script, sudo, Docker, Node, or npm
is required.

Auth state is volatile and persistence is explicitly `Unsupported`; migrations are not applied. Engine,
models, presets, gateway, updates, restore, benchmark, and harness domain operations remain explicitly
unimplemented until their modules are composed.
