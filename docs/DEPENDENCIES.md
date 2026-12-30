# Radyard dependencies

Status: Phase 1 proposed dependency contract. Exact application pins remain release gates.

## Target host requirements

The only intended host requirements are:

- Linux with the `amdgpu` driver and a ROCm version supported by the selected Radiance release.
- git, CMake 3.25 or newer (Radiance's actual build/presets requirement), Ninja, and systemd.
- A C++20 host compiler for native Radiance/plugin builds; ROCm clang for device code.
- A pinned reverse proxy such as Caddy for TLS termination. The app binds to localhost by default and does not serve TLS itself.
- Audited `libargon2` runtime/development files for the isolated auth FFI package. Blood crypto/TLS is not used for security decisions.

The optional host helper uses Bash, curl, jq, util-linux flock, coreutils, awk, sed, diff and tar with xz. Workspace runs require Bubblewrap with unprivileged namespaces and a static adapter bridge built with Go 1.27.1 (standard library only). The bridge binary is separate from the Blood application. The DeepSeek headless adapter on Linux x86-64 uses its own Node 24.22.3 and npm lockfile, plus the Ubuntu glibc loader, libstdc++, libgcc, libdl, libpthread and libm. microPi uses the static upi-v0.5.23 release. No Docker, distro Python or system Node is required. BetterBench's standalone Python environment is a later benchmark-specific dependency, not a frontend dependency.

## Proposed supported baseline

Subject to hardware validation, use Ubuntu 24.04.5 LTS + HWE kernel 7.0 + exact ROCm 10.1.0 for the detected Radeon/Ryzen cards. Ubuntu 26.10 is experimental because the cited AMD matrices do not list it for Radiance's documented ROCm versions. Pin and hold ROCm, amdgpu, compiler, and kernel packages; use versioned `ROCM_PATH` and Radiance install prefixes.

## Build and research tools

| Tool | Phase 1 status / pin |
|---|---|
| Blood | 0.0.26 archive used for research; final compiler and standard-library store must be deliberately matched to one exact source pin. |
| Clang/LLD | Research-local Ubuntu 22.1.8; pin the target toolchain before production builds. |
| CMake | Host 4.3.4 used for detection; minimum supported build requirement is 3.25. |
| Ninja | Host 1.13.2 used for detection. |
| git | Host 2.55.0 used for source mirroring. |
| Playwright or equivalent | Dev/CI-only browser E2E; never a target runtime or build dependency. |

## Runtime and packaging gates

- The frontend is intended to ship as a self-contained binary. Static/musl linking is not proven; the current native probe is dynamically linked to glibc. Choose and test oldest-supported-glibc bundling or a musl sysroot before claiming portability.
- SQLite access uses Blood `sql`/`sql.sqlite`/`bsqlite`; no SQLite C-library dependency is assumed. Backup implementation must address the `export_bytes` 128 MiB cap, writer contention, active-transaction errors, and reopen verification.
- Radiance and plugins remain native engine dependencies managed by the `engine` module, with versioned installs and `RADIANCE_HOME` selection.
- All application state lives under one configurable data directory. Model weights are referenced by revision rather than copied into snapshots.

## Development-only upstream tools

The built-in Radiance dashboard may be rebuilt with its own npm tooling when upstream changes require it. That tooling is not a Radyard runtime or build dependency; Radyard's own web shell uses server-rendered HTML and embedded assets.
