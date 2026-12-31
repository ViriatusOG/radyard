# Radyard project state

Last updated: 2026-12-30

## Current phase

The local integration on `next` includes upstream packaging checkpoint `6f70886`, file-backed accounts, model controls, single-turn chat and the Playwright suite. Local verification passed 191 Blood tests and Chrome tests. Native HIP, Radiance, both isolated adapters and a live browser comparison were exercised on one Ubuntu 26.10 AMD host. Hosted CI remains pending. This is a pre-release integration state, not production approval. Durable initialization checkpoint `48f58b60595968ec6d2763c413b7f003e49171db` and tag `v0.1.0-next.10+48f58b6`, Phase 7 checkpoint `8330ec701aed36aa387adb72e3e44de8f8651440`, and the Option B design remain approved by the user. The native Blood spike commit `503fdf0a4da293164a253af5737c35bdd399e58b` is published on `ViriatusOG/radyard-sqlite-restore`.

## Workspace integration on next

Four primary destinations now cover Overview, Models, Playground and Settings. The web layer uses server-rendered HTML and one hash-pinned progressive enhancement script. Changes to the raw script in `interactions.blood` require updating the SHA-256 CSP entry in `view.blood`, including the script's leading and trailing newlines.

Account records include optional workspace roots. Existing account files without roots remain readable. Preset snapshots include edit history and are written separately in the private data directory. Both stores write a temporary file and rename it. One server must own each data directory. Account sessions, access events and gateway usage counters remain process-local. Gateway key hashes, policies and revocations persist in the private data directory.

The same directory holds two short-lived files. `accounts.json.reset` comes from `reset-password` and is applied at the next sign-in. `restore-pending.json` comes from `restore-backup` and is applied before anything loads at the next start, because a running server keeps this data in memory and would write over it.

Public repository search was exercised against Hugging Face. Runtime counters come from Radiance 2.14 fleet and model statistics. Chrome exercises the local gateway, simulated engine responses, settings, harness selection, saved presets, benchmark timing and narrow layouts. The standard browser suite uses offline Hub mode.

Engine logs use an optional stdin collector with segmented storage. The UI supports permissioned viewing, search, clipboard excerpts and admin retention. The preset editor can check standalone candidates with Radiance. The benchmark UI can sweep concurrency against the running model and export measurements.

The optional [Linux host integration](HOST.md) adds digest-verified public single-file downloads, a managed fleet diff and rollback, sequential preset benchmarks, engine process CPU and RSS, and isolated one-shot tasks. The isolated bridge uses a static Go helper. Native checks used Radiance v2.14.0 commit 9de96b5faed138c869a36611e8f269d229454c4c, HIP 7.15.0-0000000, a Radeon RX 9070 XT and two Radeon AI PRO R9700 boards. All three ran a checked HIP kernel. The worker verified MiniCPM5 2B IQ8R. The browser compared TP1 to TP2 on the R9700s with 96 MiB reserve. Eight simultaneous requests reached decode slots 0 through 7 and all completed. Both harnesses answered through the UI. These are functional checks, not a performance baseline.

Known limits include exact CPU attribution within a shared engine, plugin compatibility across architectures, gated and sharded downloads, persistent harness sessions and production isolation hardening. Only the specific loaded model and its required kernel and architecture plugins were validated.

## Repository rules

- GitHub repository: `https://github.com/ViriatusOG/radyard`.
- Phase work, commits, and pushes belong on `next`; `main` is production-ready only and is never pushed or force-pushed directly.
- Promotion from `next` to `main` requires a passing `make verify` and user approval of the phase/release.
- Production tags use SemVer on `main`; `next` test builds use pre-release identifiers and do not bump release tags on every commit.
- Internal `api/v1` interface versions and SQLite migration numbers are independent of app release versions.
- The app updater remains configurable and defaults to the GitHub repository, or disabled until the first tagged release exists.

## Done

- Created the Radyard repository and preserved the supplied brief as `docs/BRIEF.md`.
- Cloned Radiance 2.14.0 at `9de96b5faed138c869a36611e8f269d229454c4c`, radiance-ktq, and Blood into `.research/src/`.
- Created local mirror clones under `.research/mirrors/` and source/release archives under `.research/releases/`.
- Created checksum-verified local Blood 0.0.26 and radiance-ktq 2.14.0-r0.7.16 archives under `.research/releases/` without running an install script.
- Downloaded and validated Forgejo's Radiance v2.14.0 tag archive and the KTQ gfx1201 release tarball/checksum/manifest.
- Detected the host: Ubuntu 26.10, x86_64, AMD Ryzen 7 5800X, 16 threads; three AMD Navi 48 PCI devices are visible, but `/dev/kfd` and `/dev/dri` are absent in this environment.
- Ran all required Blood guides successfully with the local Blood 0.0.26 binary.
- Completed source-backed Radiance, radiance-ktq, and ROCm/OS compatibility research; reports are under `.research/`.
- Completed the `ui.web` research: server-rendered HTML + HTMX is the recommended default; `ui.web` remains optional pending browser and portability verification.
- Completed native Blood core probes with manually extracted Clang/LLD and libargon2: subprocess, SQLite, generic FFI, HTTP, and corrected argon2 hash/verify tests passed.
- Passed focused native SQLite `export_bytes` backup and real loopback SSE/WebSocket gate probes; `VACUUM INTO` and `ATTACH` correctly returned unsupported-usage errors.
- Consolidated the release-gate report with backup size/contention qualifications and cleartext-only network limitations.
- Passed clean-upstream native full suites: YAML 27/27 and diff 25/25, both exit 0.
- Committed the Phase 0 research checkpoint on `next`.
- Approved the Phase 0 checkpoint and conditional Blood recommendation on 2026-12-29; started Phase 1.
- Completed the acyclic module architecture and three static mockups; user selected Option B — Editorial workspace and approved it in `docs/DESIGN.md`.
- Created the 13-module Blood workspace skeleton with versioned APIs, runtimes, fakes, migrations, composition roots, and contract tests.
- Added CI, a Blood architecture checker, and a no-GPU `make verify` gate.
- Passed integrated Phase 1 verification: architecture check, `blood check`, and 31/31 tests; server and radctl binaries build and intentionally exit 2 as unimplemented skeletons.
- Approved the Phase 1 checkpoint and started Phase 2 on 2026-12-29.
- Implemented core configuration, logging, typed events, and job queue with runtime/fake tests.
- Implemented auth users, roles, permissions, sessions, audit, first-run setup, and isolated argon2 FFI with native tests.
- Implemented the Option B server-rendered web shell, first-run setup, secure cookies/CSRF, route permissions, and server composition.
- Passed integrated Phase 2 verification: architecture check, `blood check`, and 48/48 tests; server build and live smoke returned health 200 and dashboard 303 to setup.
- Approved the Phase 2 checkpoint and started Phase 3 on 2026-12-29.
- Implemented the Radiance engine transport, typed fleet/health/reload/model-control APIs, stable PCI inventory, and fake multi-GPU tests.
- Implemented monitor inventory, metrics, throughput, log streams, and the standalone preflight executable.
- Integrated engine/monitor adapters into the app façade and server, with live HTTP/sysfs adapters and honest simulated/unavailable statuses.
- Wired preflight into server startup with GPU-degraded and host-failure behavior; ignored the generated preflight binary.
- Passed independent Phase 3 verification: architecture check, `blood check`, and 61/61 tests; server build and live smoke returned health 200 and dashboard 303 to setup.
- Implemented the versioned restore API, snapshot/rollback state machine, retention protection, health gates, deterministic fakes, and native SQLite online-backup adapter.
- Implemented standalone `radctl` snapshot/restore/rollback/health commands with explicit unsupported-adapter diagnostics and simulated-mode labeling.
- Integrated restore DTOs, app façade methods, server composition, CSRF-protected web mutations, and restore-point views.
- Passed full Phase 4 verification: architecture check, `blood check`, and 78/78 tests; server and radctl builds and live server smoke passed.
- Attempted a durable journal follow-up, reverted its unfinished files, and retained the explicit volatile/unsupported persistence boundaries.
- Approved the Phase 4 checkpoint and started Phase 5 on 2026-12-29.
- Implemented typed model search/resolution, queued/resumable downloads, revision/checksum/path validation, encrypted-token metadata, fit estimates, and library safe-delete behavior.
- Implemented typed presets with deterministic YAML, diff/history/clone/import/export, hand-edit protection, and injected Radiance validation/apply boundaries.
- Integrated models and presets into the app façade, server, and CSRF-protected web mutations while preserving existing route IDs.
- Passed full Phase 5 verification: architecture check, `blood check`, and 100/100 tests; server build and live smoke passed.
- Approved the Phase 5 checkpoint and started Phase 6 on 2026-12-29.
- Implemented gateway API keys with hashed storage, expiry/revocation/scopes/limits, proxy streaming/cancellation contracts, quotas, and usage metadata.
- Implemented trusted plugin sources, checksum-verified versioned native installs, artifact selection, RADIANCE_HOME activation, and ABI compatibility checks.
- Implemented separate app/engine/plugin update channels with verification, snapshot/health-gated apply, compatible sets, and rollback.
- Integrated gateway, plugins, and updates into the app façade, server, and CSRF-protected web routes while preserving existing route IDs.
- Passed full Phase 6 verification: architecture check, `blood check`, and 124/124 tests; server build and live smoke passed.
- Approved the Phase 6 checkpoint and started Phase 7 on 2026-12-29.
- Implemented BetterBench benchmark runs with pinned environment metadata, quiet-GPU confirmation, request blocking, cancellation, tuning queues, retained reports, history, and comparisons.
- Implemented versioned harness adapter manifests, independent DeepSeek Harness/microPi definitions, installations, staged updates, plugins/profiles, gateway-scoped configuration, and restore participation.
- Integrated benchmark and harness into the app façade, server, permissions, and CSRF-protected web routes while preserving existing route IDs.
- Passed full Phase 7 verification: architecture check, `blood check`, and 147/147 tests; server build and live smoke passed.
- Approved the Phase 7 checkpoint and started Phase 8 on 2026-12-29.
- Implemented the permission-aware chat playground and deterministic Phase 8 composition/route tests.
- Implemented portable backup export, inspection, checksum-verified import, app-facade DTOs, server composition,
  and CSRF/`ManageRestores` web routes while preserving route IDs 0–66 and appending IDs 67–70.
- Added response security headers, explicit escaping/permission tests, `docs/INSTALL.md`, and updated the
  integration documentation. Offline `blood check` and focused server/web tests pass; live host adapters remain
  explicitly unsupported and volatile.
- Passed the complete offline `make verify` gate: architecture check OK, `blood check` OK, and 157/157 tests.
  Built preflight, server, and `radctl`; live smoke returned health 200 and dashboard/`/backups` 303 to setup.
- Added portable `radctl backup export`, `backup inspect`, and `backup import` commands with deterministic tests and documentation.
- Added opt-in restore `DurableRuntime`, filesystem journal/artifact adapters, native SQLite online-backup tests, and the clean-cache CI package fetch/argon2 setup.
- At the prior release-gate checkpoint, kept app composition roots volatile because Blood 0.0.26 does not permit these apps to name the internal `RestoreJournal` package and `DurableRuntime` initializes before an app migration call. Added a fresh-data-directory test that deliberately verified `PersistenceUnsupported`, `Volatile`, and `Unimplemented` rather than hiding that boundary.
- Added persistent external cache configuration and feasible preflight/server/radctl build and loopback smoke steps to CI; no hardware, browser E2E, external live adapter, portable packaging, or production approval is claimed.
- Release-gate verification passed the full offline `make verify` gate: architecture check OK, `blood check` OK, and 169/169 tests passed (167 executed, 2 cached). Preflight, server, and `radctl` builds succeeded; CLI smoke exited 0, server health returned 200 with security headers, and dashboard/`/backups` returned 303 to `/setup`.
- Pushed `next` and tag `v0.1.0-next.9+gc64a13f` to GitHub over SSH and verified both remote refs point to commit `c64a13fce654173484c35a284aa446dc46dcec86`.
- Added the public `RestoreInitializer` pre-initialization contract and filesystem implementation; fresh journal, reopen, interrupted recovery, tamper rejection, and unsupported volatile boundaries are tested.
- Added explicit `RADYARD_RESTORE_DURABLE=1` composition to server and `radctl`, with initialization before `DurableRuntime`, filesystem journal/artifact adapters, preserved volatile defaults, and explicit unsupported host adapters.
- Continuation verification passed the full offline `make verify` gate: architecture check OK, `blood check` OK, and 176/176 tests passed. Scoped server/radctl tests passed 24/24; server and `radctl` builds and default/durable smoke checks passed.
- Researched native `SqliteOnlineBackup.restore_image` against Blood 0.0.26 and the pinned `bf43f73334455d91990298cf84261002121e2ac1` source. Confirmed that no native online restore/import primitive exists and recorded the `export_bytes` version discrepancy; no restore implementation was changed.
- Integrated the completed native SQLite restore checkpoint across Radyard and the Blood spike branch. The real lockfile pins `503fdf0a4da293164a253af5737c35bdd399e58b`; saved image sources are distinct from the configured SQL pool. Scoped real-lockfile `blood check`, architecture check, and 52/52 restore/app tests passed (49 executed, 3 cached). The full offline `make verify` gate then passed architecture check, `blood check`, and 182/182 tests (153 executed, 29 cached). Native radctl/server startup and saved-path validation smoke checks passed; the checkpoint is ready for final commit and approval.
- Added `install.sh` for user-local installation of preflight, server, and `radctl` without sudo, Docker, Node, or npm. A full offline installation into a temporary prefix built all three binaries; installed `radctl` reported volatile status, and the installed server returned health 200 with a dashboard 303 redirect.
- Updated `install.sh` to detect repository-local Blood, Clang/LLD, and Argon2 paths automatically. A no-environment-variable offline install also built all binaries and passed installed-server smoke checks.

## Next

- Run clean hosted CI with the published `ViriatusOG/radyard-sqlite-restore` fork pin for `503fdf0a4da293164a253af5737c35bdd399e58b`.
- Validate the native SQLite connection-replacing restore on the supported application pool, including configured-reader `Busy` behavior, active transactions, failure atomicity, and power-loss recovery. The real lockfile and adapter source must retain the approved pin.
- Compose and validate live restore/backup participant, health-gate, and artifact adapters in the server and radctl roots before production integration. Default and non-SQL durable roots retain explicit unsupported adapters and volatile state.
- Compose live restore/backup participant, database, health-gate, and artifact adapters in the server and radctl roots before production integration. Default roots retain explicit unsupported adapters and volatile state; durable opt-in roots compose filesystem journal/artifact adapters but still lack live participant, database, and health-gate adapters.
- Compose live BetterBench subprocess, harness CLI/network/systemd, and benchmark/harness durable persistence adapters before production integration; do not promote to `main` without `make verify` and approval.
- Compose live gateway transport/hash, plugin native/rad-info, and update release/artifact/platform/restore/health adapters plus durable persistence before production integration; do not promote to `main` without `make verify` and approval.

## User confirmation

- Confirmed the detected Ubuntu 26.10 / Ryzen 7 5800X / AMD Navi 48 host details on 2026-12-29.
- Selected Ubuntu 24.04 LTS as the older release to support.

## Decisions and why

- Research clones and mirrors live under `.research/`, which is gitignored so large offline sources do not pollute the project commit.
- No Docker, Node/npm runtime, install script, or data deletion has been used in Phase 0. One approved sudo Clang/LLD installation was attempted but failed because the container has `no new privileges` enabled.
- Phase 0 will stop for user approval before architecture, mockups, or application code.
- Phase 1 uses server-rendered HTML + HTMX + embedded JS/CSS as the default web approach, with `ui.web` optional pending browser/portability gates.
- Option B — Editorial workspace is the approved design: light default theme, top navigation, medium density, semantic server-rendered HTML.

## Known gaps

- Blood was not initially on `PATH`; the checksum-verified manual archive install avoided an install script. No installer-script approval is currently pending.
- No GPU is visible to this execution environment, so hardware validation remains pending.
- `libargon2` is not installed system-wide or visible through `pkg-config`; locally extracted Ubuntu packages passed the corrected native hash/verify probe. Target-host packaging remains a release gate.
- System Clang 16+ and `wasm-ld` are absent. The approved `sudo apt-get update && sudo apt-get install -y clang lld` command failed with `sudo: The "no new privileges" flag is set, which prevents sudo from running as root.` Research-local Clang/LLD 22.1.8 enabled the Wasm and native probes; the target toolchain still needs to be pinned.
- AMD's cited matrices do not list Ubuntu 26.10 for Radiance's documented ROCm versions. Ubuntu 24.04.5 + HWE 7.0 + exact ROCm 10.1.0 is the preferred conditional baseline; hardware validation is still required.
- Blood recommendation: conditional GO for a time-boxed spike; production NO-GO until matching toolchain, portability, and application/browser gates pass. Native backup and streaming probes passed with documented qualifications.
- The native Blood spike commit `503fdf0a4da293164a253af5737c35bdd399e58b` is published on `ViriatusOG/radyard-sqlite-restore`; `anomalyco/blood` denied upstream push access to `ViriatusOG`, so the fork is the canonical source for SQL dependencies. Fetching the eight locked packages succeeded locally. Hosted CI execution remains pending.
- By default, core, engine, monitor, restore, models, presets, gateway, plugins, updates, benchmark, and harness app composition roots remain volatile/in-memory. Restore durable initialization is available only as an explicit opt-in in server and `radctl` through the public `RestoreInitializer` and `RADYARD_RESTORE_DURABLE=1`; other domain state remains volatile unless separately implemented. Native SQLite `restore_image` is implemented in the separate `RADYARD_RESTORE_SQLITE=1` mode using the real lockfile/source pin `503fdf0a4da293164a253af5737c35bdd399e58b`; it restores a distinct saved standalone image into the configured file-backed pool through connection replacement and `integrity_check`, while configured WAL readers return `BackupError.Busy`. Default and non-SQL durable roots retain unsupported participant, health-gate, and database-backup adapters, so portable backup export/import and snapshot/restore operations can still fail with typed errors despite passing deterministic fake round trips. `radctl` exposes portable backup export/inspect/import commands; its default state is volatile per process, while durable mode persists restore journal/artifact state and native mode additionally restores into its configured pool without claiming live participant or health-gate success. Models and presets have no live Hugging Face, filesystem, cipher, or Radiance adapters composed. External gateway API and streaming, plugin native/rad-info, update release/artifact/platform/restore/health adapters, BetterBench subprocess/standalone Python/numpy, and harness CLI/network/systemd adapters remain explicitly unsupported. Engine HTTP/sysfs adapters require validation on a real Radiance/GPU host. Real Hugging Face integration, GPU, remaining browser scenarios, portable packaging, full concurrent-writer/power-loss restore testing, and production feature tests remain future work.
