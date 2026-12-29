# Radyard Phase 0 findings

Status: **Phase 0 research findings retained; integrated pre-release release-gate checkpoint on `next`. No production approval is claimed.**
Research date: 2026-12-29 UTC.

## Scope and source pins

The supplied brief is preserved as `docs/BRIEF.md`. Research used only the requested current source repositories:

- Radiance: `https://git.stilldeadco.de/radiance/radiance-ro.git`, commit `9de96b5faed138c869a36611e8f269d229454c4c`, tag `v2.14.0`.
- radiance-ktq: `https://git.stilldeadco.de/ktquant/radiance-ktq.git`, selected tag `ktq-2.14.0-r0.7.16`, peeled commit `e0ac0dfb6d2efb089a23fad33bab7986038bdb35`.
- Blood: `https://github.com/anomalyco/blood`, local clone at `bf43f73334455d91990298cf84261002121e2ac1`; the manually installed compiler reports `blood 0.0.26 (#9278c48e, store vintage #33f2e756)`.

Local mirror clones are under `.research/mirrors/`. Release/source artifacts are under `.research/releases/`, including the Radiance v2.14.0 Forgejo archive, the KTQ source archive and gfx1201 binary tarball, its SHA-256 file and plugin manifest, and the checksum-verified Blood 0.0.26 Linux x86_64 archive. These research artifacts are gitignored to keep the project commit small; they remain available locally for offline rebuilds.

## Repository and release rules

The user added the following rules, now recorded in `docs/BRIEF.md` and `docs/STATE.md`:

- GitHub repository: `https://github.com/ViriatusOG/radyard`.
- `main` is production-ready only and is never pushed or force-pushed directly; all phase work, commits, and pushes occur on `next`.
- `next` is promoted to `main` only after `make verify` passes and the user approves the phase/release.
- Production tags use Semantic Versioning 2.0 on `main`; `next` test builds use pre-release identifiers and do not bump release tags on every commit.
- Internal module interface versions (`api/v1`) and SQLite migration numbers are separate from app release versions.
- The app updater defaults to the GitHub repository, or is disabled until the first tagged release exists.

The `next` branch is pushed to GitHub over SSH; no production branch has been pushed.

Push access is verified with the isolated `radyard_github` SSH key. `git ls-remote` confirms that `refs/heads/next` and tag `v0.1.0-next.9+gc64a13f` both point to commit `c64a13fce654173484c35a284aa446dc46dcec86`. The earlier HTTPS credential prompt and unauthenticated HTTP 404 occurred before the SSH key was authorized and are no longer current.

## Host detection and user confirmation

The host findings are recorded in `.research/host-findings.md`. The user confirmed the detected target host on 2026-12-29 and selected **Ubuntu 24.04 LTS** as the older release that must remain supported.

- OS: Ubuntu 26.10 (`stonking`), kernel `7.3.0-15-generic`, x86_64.
- CPU: AMD Ryzen 7 5800X, 8 cores / 16 threads.
- PCI inventory: three AMD Navi 48 devices at `06:00.0`, `0c:00.0`, and `0f:00.0`.
- Runtime GPU visibility: `/dev/kfd` and `/dev/dri` are absent in this execution environment; `rocminfo` exits 1 with `Unable to open /dev/kfd read-write: No such file or directory`. No hardware runtime result is claimed.
- Tools present: git 2.55.0, CMake 4.3.4, Ninja 1.13.2, systemd 261, GCC 15.3.0.
- `libargon2` is not installed system-wide or visible through `pkg-config`; Ubuntu packages were manually extracted locally for the native FFI probe, which then passed.
- Clang 16+ and `wasm-ld` are absent. The user approved `sudo apt-get update && sudo apt-get install -y clang lld`, but the command failed with `sudo: The "no new privileges" flag is set, which prevents sudo from running as root.` The failed command and error are recorded in `docs/STATE.md`.

## Radiance source findings

Full source-backed report: `.research/radiance-findings.md`. This was a source review only; no Radiance server, dashboard, build, or `rad-info` command was run.

### HTTP and admin routes

Radiance accepts `Authorization: Bearer KEY` or `X-Api-Key: KEY` when `server.api-key` or `server.api-key-env` is configured. Missing/invalid keys receive `401 authentication_error`. The key gate exempts only exact read paths `/health`, `/v1/health`, `/ping`, `/`, and `/dashboard` (and `POST /ping`), not `/metrics` or `/stats`.

Keyless admin access uses `local_operator`: loopback socket, loopback/allowed Host, and no foreign `Origin`. The special `DO_NOT_USE_UNLESS_YOU_KNOW_WHAT_YOU_ARE_DOING_enable_remote_dashboard_access_without_apikey` setting relaxes only socket/Host checks for read-only dashboard/status routes; it cannot be combined with an API key and does not make mutations remotely available.

| Route | Source-derived behavior | Caller authorization |
|---|---|---|
| `GET /admin/fleet` | Fleet version, uptime, model state/policy/bytes/progress, card ledger/telemetry, groups, host budget, warm-up queue. | Valid API key or keyless local operator; fleet guard can return `403 permission_error`. |
| `POST /admin/reload` | Re-reads configured YAML and applies a valid reload; `200 {"reloaded": PATH}` or `400` with reason. | Same fleet guard; remote keyless switch does not apply to this POST. |
| `POST /admin/reload/check` | Candidate YAML is in the request body; dry-run validation without writing or changing the fleet. Success `200 {"models":[...],"virtual":[...]}`; body over 1 MiB gives `413`; refusal gives `400`. | Same fleet guard. |
| `GET /health` | `200` only when every required pinned/preloaded model is open and each engine is healthy; otherwise `503`. `?model=NAME` checks one model. | Exempt from API-key gate; reachable clients can call it. |
| `GET /metrics` | Prometheus text merged from model engines and fleet metrics. | Valid key required when an API key is configured; otherwise `401`. |
| `GET /stats` | Per-model scheduler/request/cache/draft/job counters; explicitly not a stable public API. | Valid key required when configured; keyless remote responses are redacted unless local operator. |

Related guarded model routes include `POST /admin/models/:name/load`, `/park`, `/unload`, `/pin`, `/unpin`, and `/max-in-flight`. Load waits by default, supports `?wait=0` with `202`; unload can return `200`, `202`, or `409` depending on draining/cancellation.

### Configuration and hot reload

The parser accepts top-level `server`, `cards`, `memory`, `scheduler`, `defaults`, `models`, `groups`, and `plugin-options`; `x-` top-level keys are ignored for anchors/merge data. The complete per-model schema is generated from the engine flag table, so `radiance --help` and runtime checks are authoritative rather than the GUIDE's commonly used subset.

`SIGHUP` and `POST /admin/reload` re-read the file. `POST /admin/reload/check` performs dry-run checks without opening model files or changing the running configuration.

Process restart is required for changes to server `host`, `port`, API key/key-env, `radiance-home`, `kernels`, HTTP thread count, CORS, allowed hosts, keyless-remote flag, HTTP timeouts, max body size, trusted proxies; scheduler `keepalive`; `server.capabilities-cache`; top-level `cards`; and memory `card-headroom-mib`, `host-mib`, `host-floor-mib`, or `queue-reserve`.

Models, defaults, groups, and tunable scheduler keys can be applied without restarting the front. Removed models are unloaded; changed model arguments, card assignment, or plugin options cause that model to be unloaded/reconfigured. Metadata and request-default changes apply without touching the engine. The source also rejects non-default `flex.kv.weight` and non-`None` `park.vram` in this build; the frontend must surface that refusal.

### Built-in dashboard

The engine embeds a React/Tailwind/shadcn/Base UI dashboard with uPlot charts. Vite builds it into one document with script/style inlined; running the engine does not require Node or a CDN, although rebuilding the dashboard uses `npm ci`/`npm run embed`.

It already provides fleet overview, per-model performance, requests, sessions, details, dark/light theme, model navigation, and an API-key dialog stored in browser `localStorage`. It polls `/history` and fetches `/sessions`, `/graph`, `/server_info`, and control-vector data. The inspected dashboard does **not** call `/admin/reload` or `/admin/models/:name/:action`; Radyard must add those workflows, presets, plugins, and users/permissions rather than duplicating the existing dashboard without reason.

### Plugins and multi-GPU model control

Plugins are native `.so` files discovered through colon-separated `RADIANCE_HOME` paths, with `kernels/`, `architectures/`, and `quantizers/` subdirectories; earlier homes shadow later ones. The compiled default home derives from `CMAKE_INSTALL_FULL_DATADIR`, and the same path can be set as `server.radiance-home`.

The authoritative `abi/rad_abi.h` defines `RAD_ABI_VERSION 54u`; the README's ABI 51 table is stale. `rad-info --plugins` loads plugins from `$RADIANCE_HOME` as the engine does and accepts `--home DIRS` for candidate inspection.

Radiance supports on-demand load, park, unload, pin/unpin, TTL, preload, pools, and tensor-parallel card assignments. A significant Radyard gap is that `/admin/fleet` card objects use numeric card IDs and do not include the PCI address in the constructed status object. The frontend needs a separately verified stable PCI mapping.

Documented source requirements include Linux, git, CMake 3.21+ (3.25+ for CTest presets), Ninja, C++20, and ROCm 10.1 or 7.2 for GPU kernels. `ROCM_PATH` must be set when ROCm is not `/opt/rocm`. Versioned `-DCMAKE_INSTALL_PREFIX` builds are required so the compiled plugin path remains stable.

Old Codeberg clone URLs remain in README/GUIDE/PREPARING_YOUR_RIG documentation, but no Codeberg fetch was found in `build.sh`, `CMakePresets.json`, or `CMakeLists.txt`.

## radiance-ktq source and release findings

Full report: `.research/ktq-findings.md`.

- Selected release: `ktq-2.14.0-r0.7.16`, Forgejo release 335, published 2026-12-29T07:17:21Z.
- The tag's `radiance-target.json` and the release manifest explicitly declare Radiance `2.14.0` and plugin ABI `54`.
- Binary asset: `radiance-ktq-2.14.0-r0.7.16-linux-x86_64-gfx1201.tar.gz`, 151,606,530 bytes.
- Published and locally verified SHA-256: `022e201c4e60ac5af7e183a171abdbb92874888b80b9bf85cc6979b1965fe11e` (`sha256sum -c` returned `OK`).
- Manifest GPU targets: `gfx1201`, `gfx1200`, and `gfx12-generic`; only the gfx1201-named binary asset was published, so other target compatibility remains unverified.
- Native build requirements: CMake >=3.24, Ninja, C++20 GCC/Clang, and a Radiance v2.14.0 SDK prefix with ABI 54 headers/tools. ROCm/HIP is optional for host-only builds. Radyard must use the native CMake path because Docker is prohibited.
- `model-catalog.json` is schema version 1 with 31 curated entries, 7 families, and 4 architectures. It contains mixed-type `radiance_options`; no formal JSON Schema was found.
- Current repository/API/CI clone URLs use `git.stilldeadco.de`. Codeberg remains only in credits, historical documents, legacy variable/runner names, and design notes; no Codeberg fetch was found in inspected build/release paths.
- No independent KTQ build, runtime ABI check, or `rad-info --plugins` run was performed. Upstream release-note test claims are not independently verified here.

## Blood package research

Full reports: `.research/blood-core-findings.md` and `.research/blood-core-native-supplement.md`. Required guides were run successfully with the local Blood 0.0.26 binary:

```text
blood guide: exit 0 (45 lines)
blood guide std: exit 0 (44 lines)
blood guide packages: exit 0 (233 lines)
blood guide ffi: exit 0 (64 lines)
blood guide effects: exit 0 (75 lines)
blood guide testing: exit 0 (73 lines)
```

Offline package searches found `http` (HTTP/1.1 and HTTP/2 clients/servers, routing, OpenAPI, SSE and WebSockets), `sql`/`sql.sqlite`/`bsqlite`, `yaml` (early; YAML 1.2.2), and `ui.web` (pure browser host). JSON support is in `std.json`; subprocesses use `std.sys`; FFI uses the language `Ffi`/`std.ffi` rather than a separate first-party package.

| Need | Package and API | Observed result |
|---|---|---|
| HTTP, SSE, WebSocket | `http`: clients/servers, `SseParser`, `SseWriter`, `WsClient`, `WsConn` | Pure SSE parser, WebSocket handshake, and RFC accept-key VM probes passed. Native HTTP suite passed 4/4 tests, including the client stub/JSON probe; focused real loopback SSE and WebSocket probes also passed. Full application proxy/browser integration remains. |
| SQLite | `sql` + `sql.sqlite`; lower-level `bsqlite` | Native in-memory typed insert/query suite passed 2/2 tests. `bsqlite` documents `VACUUM INTO` and `ATTACH` as unsupported; the focused `export_bytes` backup probe passed, with final backup design review still required. |
| JSON | `std.json` | Typed encode/decode VM probe passed. |
| YAML | `yaml` (early) | Exact-commit parse/emit VM probe passed. Focused core-schema test passed; full VM suite had two timeouts. |
| Subprocesses | `std.sys` | Native real-subprocess stdout probe passed. |
| FFI | `Ffi`, `std.ffi`, `extern service` | Generic C FFI native probe passed. The corrected libargon2 hash/verify probe passed after matching the installed C header's signature. |

The initial native failures were toolchain/workspace setup issues, not package failures. With manually extracted Clang/LLD 22.1.8 and workspace-specific databases, native subprocess, SQLite, generic FFI, HTTP, and libargon2 probes passed. The initial argon2 probe's `-7` result was corrected by using the actual header signature; it is recorded in the supplement rather than hidden.

Remaining core risks are the compiler/std-store mismatch (0.0.26 archive versus source/dependency commit `bf43f733…`), unaudited Blood crypto/TLS, SQLite backup breadth/concurrency, application-level streaming integration, and portable linking.

### Focused backup and streaming gates

Full report: `.research/blood-release-gates.md`. The focused probes under `.research/blood-release-gates-tests/` passed their native checks:

- `sql_gates.blood` created a file-backed WAL database, committed rows, and verified that `VACUUM INTO` and `ATTACH DATABASE` return `sql.Error.Usage`. `export_bytes()` returned a backup image, rejected export during an active transaction with `sql.Error.Transaction`, and the reopened backup contained both rows. Native result: `picked=1 executed=1 passed=1 failed=0 refused=0` (exit 0). This supports `export_bytes` as a candidate online-backup mechanism, not a raw file copy; final backup design still needs review.
- Real loopback HTTP tests covered chunked SSE delivery, cancellation reaching server disconnect, and client close reaching server EOF. Native result: `picked=3 executed=3 passed=3 failed=0 refused=0` (exit 0). A separate HTTP server probe and WebSocket ping/pong and graceful-close probes each passed 1/1.

Qualifications: the SQLite export has a documented 128 MiB cap and must handle writer contention (`sql.Error.Busy`) and active-transaction export (`sql.Error.Transaction`). Network coverage is cleartext loopback, not TLS, HTTP/2, reverse-proxy, or real Radiance upstream coverage. Explicit abort produced server `ECONNRESET`, so applications must handle reset/error disconnects rather than assuming clean EOF. Both new probe packages also passed `blood check` and `blood lint`.

## Blood `ui.web` research

Full report: `.research/blood-web-findings.md`.

**Recommendation: conditional GO for Blood with server-rendered HTML + HTMX + embedded JS/CSS as the default frontend; NO-GO for `ui.web` as the sole frontend or for claiming a portable static binary today.**

The initial probe without Clang failed as expected:

```text
error: [lower] rejected emit: could not start clang; hint: check that the compiler exists and is executable. Blood requires Clang 16+
```

The approved sudo installation failed because of the container's `no new privileges` setting. The research agent then manually downloaded and extracted Clang/LLD 22.1.8 without an install script or system-wide installation. With that toolchain:

- `blood check pkg/preview/` passed (`ok: check`).
- The form, read-only copy field, submit button, and table probe built as `surface.wasm` (842,579 bytes), with **zero Wasm imports**.
- Node/WebAssembly smoke and form submission passed: `formValue=GraceAda`, `copiedValue=radyard://local/api-key`, `copyReadOnly=true`, `submitted=Submitted: GraceAda`.
- Blood's Wasm linker selects common-only FFI, excluding desktop Linux C sources/libraries. `ui.web` still depends on `ui` with `allow_ffi: true`; the successful zero-import artifact is evidence for the browser build, not proof that desktop packages are absent from the development host.
- Native HTML inputs provide selection/copy and read-only behavior. Ordinary canvas labels/table text use `fillText` and are not generally selectable; the table in the probe is a visual Blood layout, not a semantic HTML table.
- The JavaScript `window_render_test.js` suite passed. Focused YAML core-schema, unified-diff, HTML escape, and HTML entity VM tests passed.
- Full YAML/diff VM suites were not green: YAML had two timeouts; diff had one `step_budget_exceeded` and one timeout. Clean-upstream native full suites subsequently passed 27/27 and 25/25. The `ui.web` VM run had one pass and 25 host-effect refusals. No real-browser E2E runtime was available.
- The native GNU probe built but was dynamically linked to glibc. The musl build failed for a missing musl CRT/static libc, and package-level `-static` was rejected by Blood manifest policy. Portability is therefore unproven.
- The in-tree TodoBackend server-rendered HTMX example passes `blood check`, but its HTMX VM test was refused because host effects require native execution. Browser verification remains required.

Before Phase 1, pin Blood plus Clang/LLD, choose and test glibc or musl packaging, add dev/CI-only Playwright browser E2E, and run the server-rendered fallback in a real browser. Use escaped text, a sanitized allowlisted summary, or a sandboxed iframe with restrictive CSP for untrusted BetterBench reports; do not treat `html.Html.raw_trusted` as a sanitizer.

## ROCm and OS compatibility

Full report: `.research/rocm-support-findings.md`.

**Recommendation: conditional go for Ubuntu 24.04 LTS; no official Ubuntu 26.10 support was found for the ROCm versions documented by Radiance 2.14.0.** Radiance explicitly names ROCm 10.1 and 7.2 for GPU kernels. AMD's matrices support the detected Radeon AI PRO R9700 and RX 9070-family cards, but support is tied to specific Ubuntu point releases and kernels. The confirmed Ubuntu 26.10 / kernel `7.3.0-15-generic` host is not listed by the checked AMD matrices.

| ROCm version | AMD-documented Ubuntu support | Ubuntu 26.10 | Ubuntu 24.04 LTS |
|---|---|---|---|
| 10.1.0 | 26.04.1 (GA 7.0); 24.04.5 (HWE 7.0 for Radeon/Ryzen); 22.04.5 | Not listed | 24.04.5 with the listed kernel |
| 7.2.0 | 24.04.3 (6.8 GA or 6.14 HWE); 22.04.5 | Not listed | 24.04.3 only in this patch's matrix |
| 7.2.4 | 24.04.4 (6.8 GA or 6.17 HWE); 22.04.5 | Not listed | 24.04.4 only in this patch's matrix |

The preferred supported baseline, subject to hardware validation, is **Ubuntu 24.04.5 LTS + HWE kernel 7.0 + exact ROCm 10.1.0**, with an AMD-supported amdgpu package and package holds. A conservative alternative is Ubuntu 24.04.4 + exact ROCm 7.2.4. The current Ubuntu 26.10 host must be treated as experimental until a compatible ROCm/driver/kernel combination and GPU tests pass. ROCm 10.2.0 is not an automatic solution because Radiance 2.14.0 does not document it as supported and its AMD matrix also lacks Ubuntu 26.10.

Additional build constraints found:

- The actual top-level CMake file requires **3.24**, and presets require **3.25**, despite README/GUIDE saying 3.21+. Use CMake 3.25 or newer; the host's CMake 4.3.4 satisfies this.
- The reference configuration uses g++-14 and ROCm clang for device code. ROCm 10.1 uses AMD Clang/LLVM 24; stock LLVM 24 has a documented 1.4–3.5% fp8 prefill VOPD performance/reproducibility caveat.
- `ROCM_PATH` must be explicit for versioned installations. `RAD_HIP_RPATH` defaults on, making the build-time ROCm library path part of the binary's runtime identity.
- Set a separate `-DCMAKE_INSTALL_PREFIX` for each Radiance commit and never build over the running version. Snapshot, rebuild, health-check, and compare performance after ROCm, compiler, kernel, or amdgpu changes.

Evidence links:

- [AMD ROCm 10.1 compatibility matrix](https://rocm.docs.amd.com/en/docs-10.1.0/compatibility/compatibility-matrix.html)
- [AMD 10.1 OS support data](https://raw.githubusercontent.com/ROCm/rocm-docs/docs/10.1.0/docs/data/os-support.yaml)
- [AMD ROCm 7.2.4 compatibility matrix](https://rocm.docs.amd.com/en/docs-7.2.4/compatibility/compatibility-matrix.html)
- [AMD ROCm 7.2.4 system requirements](https://rocm.docs.amd.com/projects/install-on-linux/en/docs-7.2.4/reference/system-requirements.html)
- [AMD ROCm release history](https://rocm.docs.amd.com/en/latest/release/versions.html)

## Blood go / no-go recommendation

**Conditional GO for a time-boxed Blood spike; NO-GO for production until the release gates pass.** The evidence supports Blood's HTTP/SSE/WebSocket, SQLite, JSON, YAML, subprocess, and FFI building blocks, and the server-rendered HTML + HTMX + embedded JS/CSS approach is the recommended default frontend. `ui.web` should remain optional until real-browser, selection/accessibility, and packaging checks pass.

Production promotion requires a deliberately matched Blood compiler/std-store, native full-suite runs, a reviewed SQLite online-backup design (the `export_bytes` probe passed), completion of application-level streaming/integration tests, a portable binary strategy, audited `libargon2` packaging, and browser E2E. If any hard gate fails, use Rust or Go with the trade-offs documented in the core report rather than silently stubbing the requirement.

## Phase 0 verification and known gaps

- Required Blood guides: each invocation exited 0; see the command/line-count list above.
- Native core probes: with `BLOOD_CC=/mnt/data/dsh/workspaces/hugo/projects/radyard/.research/blood-web-tests/toolchain-local/usr/lib/llvm-22/bin/clang` and workspace-specific `BLOOD_DB` paths, the subprocess probe exited 0 (`passed=1`), SQLite exited 0 (`passed=2`), generic FFI exited 0 (`passed=1`), HTTP exited 0 (`passed=4`), and corrected libargon2 check/test exited 0 (`passed=1`). Exact setup and logs are in `.research/blood-core-native-supplement.md` and `.research/native-*.log`.
- `ui.web`: with the same extracted Clang/LLD, `blood check pkg/preview/` exited 0 and the Wasm build exited 0 (`surface.wasm`, 842,579 bytes, zero imports). Node smoke/form submission exited 0. Full YAML/diff VM suites and real-browser E2E remain documented failures/gaps.
- KTQ release checksum: `sha256sum -c radiance-ktq-2.14.0-r0.7.16-linux-x86_64-gfx1201.tar.gz.sha256` returned `OK`.
- Radiance runtime endpoints, dashboard, and `rad-info --plugins`: source-reviewed only; runtime verification remains.
- Independent KTQ native build/runtime ABI verification remains.
- Hardware tests: not run because no KFD/DRI devices are exposed.
- Focused SQLite backup and real SSE/WebSocket gate probes: passed with the qualifications above; exact commands and logs are consolidated in `.research/blood-release-gates.md`.
- Full native YAML/diff suites: clean-upstream `blood load` returned `ok: load`; YAML passed 27/27 and diff passed 25/25, both exit 0. Earlier VM timeout/budget results and the staged-workspace setup blockers remain recorded in `.research/native-*.log`.
- At the Phase 0 checkpoint, no application workspace or `Makefile` existed, so no `make verify` pass was claimed. Phase 1 subsequently added the workspace and CI gate; the integrated `make verify` run passed the architecture check, `blood check`, and 31/31 tests on 2026-12-29. This does not change the Phase 0 research findings or constitute a production release.
- Phase 2 subsequently implemented core/auth and the approved web shell. The integrated gate passed 48/48 tests, and the server smoke test returned health 200 and dashboard 303 to setup. Remaining domain and production gates are tracked in `docs/STATE.md`.
- Phase 3 subsequently implemented engine/monitor/preflight and server integration. The independent gate passed 61/61 tests; the server build and smoke test returned health 200 and dashboard 303 to setup, and standalone preflight exited 0 with GPU failures non-fatal.
- Phase 4 subsequently implemented restore contracts, snapshot/rollback/retention/health-gate state machines, a native `export_bytes` SQLite backup adapter, standalone `radctl`, and app/server/web integration. The full gate passed 78/78 tests, and server/radctl builds and server smoke passed. At that checkpoint the restore runtime was volatile and durable journal migration and native `restore_image` were explicitly unsupported; the initial release-gate checkpoint added package-level durable adapters while deliberately leaving app composition volatile, and the follow-up below adds explicit opt-in app initialization.
- Phase 5 subsequently implemented typed model search/download/library/token/fit contracts and typed preset YAML/history/validation/apply contracts, with deterministic fakes and app/server/web integration. The exact final gate passed 100/100 tests, and the server build and smoke test passed. Live Hugging Face, filesystem, cipher, and Radiance adapters and durable model/preset persistence remain future work; no hardware or browser E2E validation is claimed.
- Phase 6 subsequently implemented gateway API key/proxy/quota/usage contracts, trusted plugin source/install/compatibility/activation contracts, and separate app/engine/plugin update workflows with verification and health-gated rollback. The exact final gate passed 124/124 tests, and the server build and smoke test passed. Live gateway transport/hash, plugin native/rad-info, update release/artifact/platform/restore/health adapters and durable persistence remain future work; no real network, GPU, Radiance, or browser E2E validation is claimed.
- Phase 7 upstream review on 2026-12-29 read the BetterBench README and `docs/METHODOLOGY.md`, DeepSeek Harness `master` README, and microPi `PiG` README plus GitHub release metadata. The reviewed pins are BetterBench `v26.12.2.2` (Python >=3.10, numpy>=1.24), DeepSeek Harness `dsh-v0.4.1-alpha.1` (developer-preview prerelease), and microPi `upi-v0.5.23` (static Go release with `SHA256SUMS`). These versions inform adapter manifests and deterministic contracts; no external harness or benchmark subprocess was run.
- Phase 7 subsequently implemented benchmark runs/history/comparisons and versioned harness adapter/install/update/plugin/restore contracts with app/server/web integration and explicit permissions. The exact final gate passed 147/147 tests, and the server build and smoke test passed. Live BetterBench subprocess, harness CLI/network/systemd, and durable benchmark/harness persistence remain unsupported; no real GPU, external harness, network, or browser E2E validation is claimed.
- Phase 8 integrated the completed playground and portable backup contracts. The app façade now exposes web-facing backup DTOs/typed errors, the server composes `BackupService`, and the web appends CSRF/`ManageRestores` backup routes 67–70 without changing route IDs 0–66. Offline `blood check` passed with Blood 0.0.26 and external caches; focused server composition tests passed 7/7 and web route tests passed 12/12. The live server still labels volatile/unsupported adapters honestly, and `radctl` exposes backup export/import commands with deterministic tests. See `docs/INSTALL.md` for the supported baseline, build/run commands, archive workflow, and production gates.
- The complete Phase 8 offline `make verify` gate passed architecture check, `blood check`, and 157/157 tests. Preflight, server, and `radctl` builds succeeded; live smoke returned health 200 and dashboard/`/backups` 303 to setup. The first smoke attempt was blocked by a missing configured data directory, and the successful rerun used an existing writable directory as documented.

## Release-gate integration update

The release-gate checkpoint preserves the Phase 0 research evidence while recording the current implementation boundaries. The restore package now contains an opt-in `DurableRuntime`, versioned/checksummed filesystem journal, filesystem artifact store, and native SQLite online-backup adapter with deterministic/native tests. These package capabilities do not make the app roots durable.

Blood 0.0.26 restricts the internal `radyard.restore.internal` package to the restore subtree. Consequently, `apps/server` and `apps/radctl` cannot declare the internal journal dependency needed for a pre-initialization migration layer. A bootstrap that provides `DurableRuntime` before calling `migrate()` was rejected during integration because the runtime loads its initial state during layer initialization. At that checkpoint, the app roots therefore retained the existing volatile runtime and explicit unsupported host adapters. A scoped fresh-data-directory test in `radctl` deliberately verified `PersistenceUnsupported`, `Volatile`, and `Unimplemented`; it did not claim a durable app composition or hide the initialization failure mode. The follow-up below adds the public boundary and explicit durable app selection.

The radctl portable backup export, inspect, and import commands are implemented and covered by deterministic tests. CI now fetches locked packages before offline verification, installs the argon2 development/runtime dependency, uses a persistent external `BLOOD_CACHE_DIR`, and includes feasible preflight/server/radctl build and loopback smoke steps. No real GPU, browser E2E, external live adapter, portable packaging, power-loss, or production approval is claimed. Exact remaining production gates are listed in [INSTALL.md](INSTALL.md) and [STATE.md](STATE.md).

The release-gate run passed the full offline `make verify` command with Blood 0.0.26: architecture check OK, `blood check` OK, and 169/169 tests passed (167 executed, 2 cached). Preflight, server, and `radctl` built successfully. CLI smoke exited 0; server smoke returned health 200 with security headers and dashboard/`/backups` 303 responses to `/setup`.

## Durable initialization follow-up

The continuation checkpoint adds the public `RestoreInitializer` service and implements it with `FilesystemJournal`. Migration, loading, interrupted-operation recovery, and persistence occur before `DurableRuntime` loads. Server and `radctl` select this path explicitly with `RADYARD_RESTORE_DURABLE=1`; their default volatile roots and unsupported host adapters remain unchanged. Filesystem artifact storage is composed in durable mode, but live participant, health-gate, database-backup, and native `restore_image` behavior remains unsupported.

The continuation run passed the full offline `make verify` command with Blood 0.0.26: architecture check OK, `blood check` OK, and 176/176 tests passed. Scoped server/radctl tests passed 24/24. Server and `radctl` builds succeeded; default and durable smoke checks returned the expected volatile/durable status and health responses, while an invalid durable journal produced a typed startup failure. No real GPU, browser E2E, external live adapter, portable packaging, power-loss, or production approval is claimed.

## Native SQLite restore research update

Read-only research inspected the existing restore adapter/tests and Blood 0.0.26 plus the pinned `bf43f73334455d91990298cf84261002121e2ac1` source. No files or install scripts were changed during that research.

- The workspace names Blood `0.0.26`, while the lockfile pins the later development commit. That commit contains `Sqlite.export_bytes`, which the release migration identifies as a 0.0.27 addition; strict `v0.0.26` does not contain it. This discrepancy remains a toolchain/source-pin production gate.
- The inspected source exposes export but no restore/import operation on an already-composed file-backed `sql.sqlite` pool. `bsqlite.Database.open_memory` imports into a private memory pager, not an existing file-backed WAL database.
- The C compatibility shim explicitly reports that `sqlite3_backup_init` and the related online backup API are unsupported. Raw-writing an exported standalone image over a live WAL main file would not reconcile existing WAL/SHM state or reader snapshots.
- The current engine passes the same manifest database path to `write_image`, `verify_image`, and `restore_image`, so any implementation must first define whether that path is the saved image, the live destination, or both.

Options requiring user selection:

1. **Blood native restore spike:** add a native restore primitive and pool integration, update source/toolchain pins, and test WAL round trips, contention, readers, schema changes, and failure atomicity.
2. **Explicit offline restore:** stage and verify an image, atomically replace the database while the application is stopped, reopen it, and document that no online active-pool restore is claimed.
3. **Retain the unsupported boundary:** keep `BackupError.Unsupported` until upstream Blood provides the required primitive; do not substitute a raw copy or claim online restore.

## Native SQLite restore integration checkpoint

The completed native spike is preserved in `packages/restore/sqlite` and `.research/src/blood`; this integration does not edit either. The real `package.lock` and adapter manifests pin `bsqlite`, `sql`, and `sql.sqlite` to `503fdf0a4da293164a253af5737c35bdd399e58b`, and verification uses the populated canonical offline cache rather than a regenerated lockfile.

The Blood commit is published on branch `radyard-sqlite-restore` in `ViriatusOG/radyard-sqlite-restore`; `anomalyco/blood` denied upstream push access to `ViriatusOG`, so the fork is the canonical source for SQL dependencies. The fork is private, so hosted CI requires GitHub credentials or a public fork; hosted CI execution remains pending.

The public `database_path` contract now explicitly names a saved standalone image source. The composed `sql.sqlite.Sqlite` pool is the restore destination, so capture and import no longer imply that the live WAL main file is the image path. Server and radctl native mode requires both `RADYARD_RESTORE_DURABLE=1` and `RADYARD_RESTORE_SQLITE=1`, with `RADYARD_RESTORE_SQLITE_DATABASE` and a distinct `RADYARD_RESTORE_SAVED_IMAGE`; identical paths fail with `InvalidInput` before journal initialization. Default volatile and non-SQL durable roots retain their existing unsupported adapters.

Native `SqliteOnlineBackup.restore_image` reads the saved image and restores it into the active pool through connection-replacing `restore_bytes`, followed by `integrity_check`. It does not raw-copy the live WAL main file or claim SQLite's online backup API. Configured WAL readers return `BackupError.Busy`; in-memory and older SQLite layers retain `BackupError.Unsupported`. Participant and health-gate adapters remain unsupported, and no real GPU, browser E2E, external live adapter, portable packaging, power-loss, or production approval is claimed.

Final real-lockfile verification passed `blood check --offline`, the architecture check, scoped restore/app tests, and the full offline `make verify` gate with 182/182 tests (153 executed, 29 cached). Native Blood restore tests passed 5/5 and Radyard adapter tests passed 5/5. Native radctl and server startup smoke checks passed, including rejection of identical live and saved paths. The checkpoint is ready for final commit and approval; hosted CI execution remains pending, with the Blood fork published for clean fetches.
