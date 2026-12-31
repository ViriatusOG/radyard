# Radyard architecture

Status: **Integrated pre-release architecture on `next`**. This document defines boundaries and contracts; application code and deterministic integration tests exist, but browser tests, hardware tests, live host adapters, portable packaging, and production release gates remain open.

Sources: the saved build brief and the approved Phase 0 findings in [FINDINGS.md](FINDINGS.md). Blood package and effect syntax was checked against Blood 0.0.26's package/effects guides in the local research checkout.

## 1. Design invariants

1. **One workspace, many packages.** A Blood workspace groups packages; it does not turn modules into one undifferentiated application. Each domain module owns its implementation, public contract, persistence, tests, and documentation.
2. **Public contracts are small and versioned.** Every module has an `api/v1` package containing only public types, service interfaces, and contract tests. Implementations, migrations, host capabilities, and fake implementations stay outside that package.
3. **No internal imports across modules.** Production code may import another module's public `api/v1` package only when the dependency graph below allows that edge. It may not import another module's runtime, migrations, fake package, or executable composition root.
4. **No cross-module table access.** A module reads and writes only tables whose names it owns. There are no cross-module foreign keys, joins, or direct queries. Opaque IDs cross boundaries as values; behavior crosses boundaries through public APIs or typed events.
5. **Own migrations.** Each module runtime has its own migration directory and schema ledger. Migration numbers are local to that module and are independent of both the `api/v1` contract version and the application's Semantic Versioning release number.
6. **Effects make tests interchangeable.** Libraries declare services with Blood `needs`/`fails`; roots and tests use `provide { ... }` to select live, in-memory, or simulated layers. A fake never silently pretends that an unsupported host operation succeeded.
7. **Synchronous consistency, asynchronous notification.** Public API calls handle transactions and required ordering. The typed internal event bus handles notifications, audit records, and other at-least-once workflows; a required snapshot or health gate is a synchronous API call, not a fire-and-forget event.
8. **The web presentation layer has no private backend access.** `web` depends on the public application façade and its own route contract, never directly on another module's runtime or persistence.

## 2. Blood workspace and package layout

The proposed root layout is:

```text
workspace.blood                 # Workspace { members: ["packages/**", "apps/**", "tools/**"] }
packages/
  <module>/
    api/v1/
      package.blood             # e.g. name: "radyard.core.api.v1"
      src/<module>_api.blood    # public types and service interfaces only
      README.md                 # contract and compatibility policy
      *_contract_tests.blood
    runtime/
      package.blood
      src/
      migrations/               # 0001_*.sql, 0002_*.sql, ...
      README.md
      *_tests.blood
    fake/
      package.blood             # in-memory/simulated layers for tests
      src/
  app/
    api/v1/                     # public application façade used by web
      package.blood
      src/app_api.blood
      README.md
      *_contract_tests.blood
  web/                          # also follows the <module> layout above
  auth/argon2/                  # small isolated libargon2 FFI package
apps/
  server/
    package.blood
    src/main.blood              # composition root; wires live effects and routes
  radctl/
    package.blood
    src/main.blood              # SSH/CLI restore path independent of the web app
tools/
  architecture_check/
    package.blood
    src/main.blood              # dev/CI-only forbidden-import checker
```

The `<module>` set is exactly `core`, `auth`, `gateway`, `engine`, `models`, `presets`, `plugins`, `updates`, `restore`, `benchmark`, `harness`, `monitor`, and `web`. Every one has its own `api/v1`, `runtime`, and `fake` package. `app/api/v1` is a façade contract, not an additional domain module and not a substitute for any module API.

Package names use dots rather than path separators, for example `radyard.core.api.v1`, `radyard.core`, and `radyard.core.fake`. Each package has a `package.blood`; fetched dependencies are pinned by the applicable `package.lock` files. The workspace pins one exact Blood compiler/toolchain and a deliberately matched standard-library store. Capabilities are declared narrowly on every package; host access is granted only where needed.

Tests are sibling `*_tests.blood` files or inline test blocks, as supported by Blood. Production packages never import another module's `fake` package; tests may use fakes as test-only dependencies and provide them at the root.

The restore subtree additionally contains `internal`, `filesystem`, and `sqlite` package boundaries. `internal` is intentionally visible only within `packages/restore`; applications cannot declare it as a dependency. `filesystem` provides opt-in journal/artifact layers, and `sqlite` provides the native backup/restore adapter. Default app roots remain volatile; durable selection is explicit through the public initializer and an environment opt-in.

## 3. Module contracts, persistence, and dependencies

The table is the ownership contract. “Dependencies” means permitted production package dependencies, not a requirement to call every listed module.

| Module | Responsibility and public `api/v1` surface | Own tables and migrations | Permitted module dependencies |
|---|---|---|---|
| `core` | Configuration, logging, errors, typed event bus, and job queue. API: `Config`, `Logger`, `EventBus`, `JobQueue`, event envelopes. | `core_schema_migrations`, `core_jobs`, `core_job_attempts`, `core_event_outbox`. | None. |
| `auth` | Users, roles, permissions, sessions, and audit log. API: `AuthService`, `SessionService`, `AuditService`, permission and session DTOs. | `auth_schema_migrations`, `auth_users`, `auth_roles`, `auth_permissions`, `auth_user_roles`, `auth_sessions`, `auth_audit_log`. | `core`. |
| `gateway` | Client-facing API proxy, API keys, quotas, and usage records. API: `GatewayService`, `ApiKeyService`, `UsageService`, proxy DTOs. It calls `engine` for Radiance transport. | `gateway_schema_migrations`, `gateway_api_keys`, `gateway_key_scopes`, `gateway_quotas`, `gateway_usage_records`. | `core`, `auth`, `engine`, `models`. |
| `engine` | The only module that talks to Radiance HTTP/admin routes, Radiance systemd units, and Radiance builds. API: `EngineService`, `RadianceTransport`, `EngineBuildService`, fleet/health/model-control DTOs. | `engine_schema_migrations`, `engine_builds`, `engine_service_state`, `engine_operation_runs`, `engine_card_mappings`. | `core`, `restore`. |
| `models` | Hugging Face search, resumable downloads, revision pinning, checksums, encrypted token metadata, and local library. API: `ModelService`, `ModelDownloadService`, `ModelLibrary`. | `models_schema_migrations`, `models_sources`, `models_revisions`, `models_files`, `models_downloads`, `models_tokens`. | `core`, `auth`, `engine`, `restore`. |
| `presets` | Typed per-model settings, raw YAML, generation, validation, diff, history, clone/import/export. API: `PresetService`, `PresetSchema`, `PresetValidation`. | `presets_schema_migrations`, `preset_definitions`, `preset_versions`, `preset_history`, `preset_yaml`. | `core`, `models`, `engine`, `plugins`, `restore`. |
| `plugins` | Out-of-tree native plugin sources, installation, activation, compatibility, and plugin update operations. API: `PluginService`, `PluginSource`, `PluginVersion`, `PluginCompatibility`. | `plugins_schema_migrations`, `plugin_sources`, `plugin_versions`, `plugin_installations`, `plugin_compatibility`. | `core`, `engine`, `restore`. |
| `updates` | App, engine, and plugin update channels, candidates, approval, and update runs. API: `UpdateService`, `UpdateChannel`, `UpdateCandidate`, `UpdateRun`. | `updates_schema_migrations`, `update_sources`, `update_candidates`, `update_runs`. | `core`, `engine`, `plugins`, `restore`. |
| `restore` | Snapshots, consistent database backups, portable backup export/import, rollback, retention, and health-gate participants. API: `RestoreService`, `RestoreInitializer`, `BackupService`, `SnapshotParticipant`, `Snapshot`, `RestorePoint`. | `restore_schema_migrations`, `restore_points`, `restore_operations`, `restore_artifacts`. | `core` only in its runtime. |
| `benchmark` | BetterBench subprocess runs, results history, reports, and comparisons. API: `BenchmarkService`, `BenchmarkRun`, `BenchmarkResult`, `BenchmarkComparison`. | `benchmark_schema_migrations`, `benchmark_runs`, `benchmark_results`, `benchmark_reports`, `benchmark_comparisons`. | `core`, `engine`, `models`, `presets`, `gateway`, `monitor`, `updates`, `restore`. |
| `harness` | Harness adapters, install/run/update/plugin operations, profiles, and restore participation. API: `HarnessService`, `HarnessAdapter`, `HarnessInstallation`, `HarnessPlugin`. | `harness_schema_migrations`, `harness_adapters`, `harness_installations`, `harness_plugins`, `harness_profiles`. | `core`, `gateway`, `updates`, `restore`. |
| `monitor` | GPU/VRAM/temperature/power/throughput samples and engine log positions. API: `MonitorService`, `MetricSample`, `LogStream`, `FleetSnapshot`. | `monitor_schema_migrations`, `monitor_samples`, `monitor_log_positions`, `monitor_events`. | `core`, `engine`, `restore`. |
| `web` | Server-rendered UI and optional `ui.web` presentation adapter. API: `WebRoutes`, `WebAssets`, route/view DTOs for the server composition root. | `web_schema_migrations`, `web_ui_preferences`, `web_view_state`; it does not own auth sessions or domain records. | `app/api/v1`, plus its own `web/api/v1`; external Blood rendering packages are allowed. |

Snapshot participant providers (`engine`, `models`, `presets`, `plugins`, `benchmark`, `harness`, and `monitor`) depend on `restore/api/v1` for that contract. These are edges **to** the restore contract; restore's runtime never imports those provider packages. The app composition root can provide the app-version participant without becoming a domain module dependency.

## 4. Module responsibilities and Phase 0 constraints

### `core`

Core owns the typed internal event bus. Its API defines an envelope with a schema version, topic, typed payload variant, event ID, timestamp, trace ID, and causation ID. Event payload types live in core's public contract so the bus itself does not need to import every module. Modules declare the event variants they publish and consume. The bus supports idempotency, per-aggregate ordering, and a durable outbox in core-owned tables. Events are internal and are not exposed to browsers as an untyped public API.

Core also owns job-queue contracts and durable job state. A job handler runs in the module that owns the operation; other modules receive only the public result or typed event. Configuration is read through core's API, never by another module opening core's tables.

### `auth`

Auth owns the argon2id boundary. The small `auth/argon2` FFI package isolates `libargon2`; other modules see only auth's password hash/verify service. Blood's unaudited crypto is not used for security decisions. Password hashing, random tokens, secure HttpOnly/SameSite cookies, CSRF protection, login rate limiting, deny-by-default authorization, model-scoped permissions, and audit records remain server-side responsibilities. TLS is terminated by the reverse proxy; the app does not claim Blood TLS as an audited substitute.

### Request handling

`packages/web/runtime` runs every page and form on a pool of 64 worker threads, so a slow engine, host tool or Hugging Face call never holds up another page. `/health` and unknown paths answer on the network thread. Form posts other than setup, sign in and sign out share 40 places, and more get 503, so the remaining workers stay free for pages. A benchmark batch takes one place for each parallel request and sends them from the server, because a browser opens only six connections to one server.

Services that a worker reaches are `shareable`, which the compiler enforces: their state sits in a `Mutex` or `Atomic`. Never hold one of those locks while calling the engine or a host tool. Work that must not overlap takes a `Turns` place in `apps/server`: one preset activation at a time, during which reviews and model load and unload are refused, and one harness task, install or removal at a time. Settings from the environment are read once at startup.

### Other apps

`packages/web/runtime/src/apps.blood` serves the `/v1` routes. The network thread checks the key before it reads the body. A worker then checks the owner's permission, the single top-level `model` and the key's limits through `open_gateway_request`, and hands the network thread an upstream request. The network thread carries the reply through `http.PipeLane`, so an open stream holds no worker and none of the 40 slow places. It takes at most 64 replies.

Paths come from the route table and client headers are not forwarded, so a key cannot reach Radiance's admin routes. Only `Content-Type` and `Retry-After` come back from the engine's headers.

Every admitted request must be settled once, or it keeps counting against its key. A connection can end before, during or after the worker's check, so both sides go through `Replies`. When an app hangs up, the engine is stopped at its next output. Until then, during a model load or a reply that is not streamed, the engine carries on and the place stays taken.

### `engine`

Engine encapsulates the source-derived Radiance routes and their authorization behavior: `/admin/fleet`, `/admin/reload`, `/admin/reload/check`, `/health`, `/metrics`, and `/stats`, plus model load/park/unload/pin operations. It handles API-key and keyless `local_operator` access rules rather than exposing those details to other modules. `/health` and `/metrics` are not treated as interchangeable: health gates use `/health`, while metrics remain protected when an API key is configured.

Engine owns the stable PCI-address mapping because the inspected `/admin/fleet` status objects use numeric card IDs without PCI addresses. It never hard-codes GPU count, order, model, or IDs. Radiance builds use separate versioned install prefixes, an explicit `ROCM_PATH`, and a `current` symlink; no Docker is used. The engine API exposes the operations needed by presets, plugins, updates, monitoring, benchmarking, and restore without letting those modules talk to Radiance directly.

The current source baseline is Radiance **2.14.0 / ABI 54**. Plugin compatibility is checked at runtime from the candidate engine and plugin manifests, `radiance-target.json`, and `rad-info --plugins`; ABI 54 is not hard-coded as a permanent universal rule. The currently inspected KTQ release is `ktq-2.14.0-r0.7.16`, whose manifest declares Radiance 2.14.0 and ABI 54.

### `models`

Models owns Hugging Face search and downloads. Downloads are queued, resumable, pinned to a commit revision, checksum-verified, and protected against path traversal. Gated-model tokens are encrypted and never logged. Support and fit estimates are labeled as estimates and use engine-provided inventory/capacity information. The local library records revisions and safe-delete relationships through models' own tables and public API, not through presets' tables.

### `presets`

Presets owns typed schemas and generated `radiance.yaml`. It uses models for model identity/revision and plugins for plugin option/schema information. Validation is delegated to engine operations for `radiance --check` and `POST /admin/reload/check`; the candidate diff is shown before applying. Hot reload and restart requirements follow Radiance's actual behavior, and hand edits are never silently overwritten.

### `plugins`

Plugins owns trusted Git/Forgejo sources, checksums, versioned installation directories, candidate activation, and `RADIANCE_HOME` metadata. Native `.so` installation is admin-only. The engine performs the candidate `rad-info --plugins` inspection and ABI check before activation; plugins does not bypass that check. Each version installs in its own directory, activation changes `RADIANCE_HOME`, and files inside an installed Radiance version are never modified.

### `updates`

Updates owns separate app, engine, and plugin updaters. Release checks are manual by default and may be scheduled optionally. The **app updater is configurable and GitHub-based by default**: the default repository is `https://github.com/ViriatusOG/radyard`, but updates remain disabled until an admin configures the source and the first tagged release exists. App artifacts require checksum and signature verification. The engine source URL remains configurable and defaults to `https://git.stilldeadco.de/radiance/radiance-ro.git`; the UI shows the last source-change date because that repository is updated by hand. Plugin releases come from the configured KTQ repository and are filtered against the installed engine ABI.

The update flow is download, verify, snapshot through `restore`, apply, health check, then commit or automatic rollback. Engine and plugins form one compatible set. A health gate requires engine startup, `/health`, plugin loading, and one short real request to each pinned model. App updates retain the previous binary and use a symlink switch plus systemd health watchdog; engine updates use new versioned prefixes.

### `restore`

Restore owns snapshot metadata and the backup/restore state machine. `SnapshotParticipant` is a public service interface in `restore/api/v1`; engine, models, presets, plugins, benchmark, harness, monitor, and the app composition root provide their own fragments without restore importing their internals. This inversion keeps restore low-level and acyclic. Each participant declares what it captures, what it restores, and how it validates the result. The version 1 `BackupService` adds portable archive export, inspection, and validated import; import registers a snapshot and the existing restore state machine performs the later restore/rollback transition.

The snapshot manifest contains app version, engine source commit and installed build directory, ROCm/compiler/kernel versions, plugin versions and files, generated and hand-written config, presets, harness versions/plugins/lockfiles/configs, and a consistent database backup. Model weights are referenced by revision rather than copied. Restore never deletes the last known good snapshot and never prunes installed builds or plugin files needed by a snapshot. Durable transitions are designed to survive power loss, but power-loss validation and live host adapters remain production gates. `radctl restore` uses the same public restore contract when the web app cannot start.

**SQLite backup and restore qualification.** The application database runs in WAL mode and is backed up with the SQLite online backup API, never by raw file copying. Blood's `bsqlite` does not support `VACUUM INTO` or `ATTACH`; the native `SqliteOnlineBackup` adapter uses `export_bytes`, retries bounded writer contention, handles active transactions, enforces the **128 MiB cap**, and reopens images for integrity verification. `restore_image(path)` treats `path` as the saved standalone image source and the composed `sql.sqlite.Sqlite` pool as the destination. The native connection-replacing `restore_bytes` path is available only with the real lockfile/source pin `503fdf0a4da293164a253af5737c35bdd399e58b`; configured WAL readers return `BackupError.Busy`, while in-memory and older SQLite layers retain `BackupError.Unsupported`. The adapter is not silently composed by default app roots; native mode requires both `RADYARD_RESTORE_DURABLE=1` and `RADYARD_RESTORE_SQLITE=1`, plus distinct live and saved paths.

**Durable initialization boundary.** `DurableRuntime` loads its initial state during layer initialization, while `FilesystemJournal.migrate()` creates and verifies a missing journal. Blood 0.0.26 does not allow `apps/server` or `apps/radctl` to depend on the internal `RestoreJournal` package. The public `RestoreInitializer` service provides the required pre-initialization boundary: `FilesystemJournal.initialize()` migrates, loads, recovers, and saves before the app provides `DurableRuntime`. Both app roots select this path only with `RADYARD_RESTORE_DURABLE=1`; their defaults remain volatile. Fresh-directory, reopen, tamper, recovery, and startup-failure tests cover the boundary. Non-SQL durable mode retains unsupported participant/database/health-gate adapters; native SQLite mode additionally composes a dedicated pool and native adapter while those participant and health-gate boundaries remain unsupported.

### `benchmark`

Benchmark runs BetterBench unmodified in its own pinned virtual environment with a pinned standalone Python and numpy. It invokes BetterBench as a subprocess and never rewrites it in Blood. Updates to BetterBench go through `updates` and are covered by restore points. Runs record model revision, preset version, engine commit, plugin version, cards, tensor-parallel width, power limit, and note. Results and HTML reports are retained in benchmark-owned tables/files; reports are untrusted and are escaped, sanitized with an allowlist, or served in a restrictive sandboxed iframe with CSP. Sequential runs are labeled as unpaired and small differences as possible noise; `betterbench ab` is used only when endpoints can run under equal conditions. Tests use a fake OpenAI-compatible server.

### `harness`

Harness talks to DeepSeek Harness, microPi, and later adapters only through CLI, config files, and network APIs. It never imports, vendors, or patches harness code. Versioned adapter manifests declare detect/install/configure/start/stop/health/version/releases/update/plugin/snapshot/restore operations; the UI is generated from those declarations. A fake harness can be added without rebuilding the app. Each installation has its own directory and pinned runtime, self-update is disabled, and each harness runs as an unprivileged systemd-sandboxed user with access only to approved workspaces. Harness web interfaces remain on localhost behind the authenticating reverse proxy.

Harness obtains its own gateway API key, limited to chosen models, and health checks a real request/tool call through gateway before activation. Plugin and profile lockfiles are versioned. Snapshots are provided through the restore participant interface, and rollback does not delete newer harness sessions or user data; incompatible older data is preserved with a warning.

### `monitor`

Monitor consumes engine-provided fleet, metrics, telemetry, and log streams. It owns samples, log positions, and monitor events, but does not open engine tables or call Radiance directly. Fake inventories of 1, 2, 3, 4, and 8 cards, including mixed sizes and failed cards, are contract-test inputs.

## 5. Web boundary and frontend choice

`web` uses **only the public app API** for application behavior. Its production runtime may import `radyard.app.api.v1`, its own `radyard.web.api.v1`, and external Blood HTTP/HTML/rendering packages. It may not import `core`, `auth`, `gateway`, `engine`, `models`, `presets`, `plugins`, `updates`, `restore`, `benchmark`, `harness`, or `monitor` API packages directly, and it never imports their runtimes or tables. The app façade exposes use-case methods and DTOs for dashboard, models, presets, keys, updates, restore, portable backup, benchmark, harness, and playground workflows. `apps/server` implements that façade by composing module APIs, including `BackupService`, and provides the live effects at the root.

The default frontend is **server-rendered HTML + HTMX + minimal embedded JavaScript/CSS**, with zero Node/npm build step and zero Node/npm runtime dependency. This follows the Phase 0 recommendation and avoids treating the unfinished `ui.web` path as the sole frontend. Forms use normal server routes, fragments use HTMX, escaped HTML builders are used for untrusted content, and every route is authorized on the server rather than only hidden in the UI.

Phase 8 preserves route IDs 0–66 and appends playground IDs 62–66 and backup IDs 67–70. `GET /backups` and the CSRF-checked export/inspect/import POST routes require `ManageRestores`. Export returns a portable archive download; inspect/import accept size-capped Base64 and use typed backup errors. Responses add CSP, frame, permissions, referrer, nosniff, and no-store headers.

**`ui.web` is optional**, behind an explicit feature flag and a separate presentation adapter. It uses the same public app API through the app's HTTP/SSE contract; it does not gain direct access to module internals. It remains optional until real-browser E2E, text selection/copying and accessibility, YAML/diff behavior, and packaging checks pass. The successful zero-import Wasm probe is not treated as proof of a portable static binary or of real-browser coverage. The built-in Radiance dashboard is reused or linked where it already provides fleet/model performance views; Radyard adds the missing users, presets, plugins, update, restore, and workflow views rather than duplicating it without reason.

## 6. Dependency graph

Arrows mean **“depends on”**: `A --> B` means module/package A may import B's public API. The table in section 3 is the authoritative allowed-dependency list. Test-only fake edges are excluded from this production graph.

```mermaid
flowchart LR
  auth --> core
  engine --> core
  engine --> restore
  restore --> core
  models --> core
  models --> auth
  models --> engine
  models --> restore
  plugins --> core
  plugins --> engine
  plugins --> restore
  monitor --> core
  monitor --> engine
  monitor --> restore
  presets --> core
  presets --> models
  presets --> engine
  presets --> plugins
  presets --> restore
  gateway --> core
  gateway --> auth
  gateway --> engine
  gateway --> models
  updates --> core
  updates --> engine
  updates --> plugins
  updates --> restore
  harness --> core
  harness --> gateway
  harness --> updates
  harness --> restore
  benchmark --> core
  benchmark --> engine
  benchmark --> models
  benchmark --> presets
  benchmark --> gateway
  benchmark --> monitor
  benchmark --> updates
  benchmark --> restore
  app_api["app/api/v1"] --> core
  app_api --> auth
  app_api --> gateway
  app_api --> engine
  app_api --> models
  app_api --> presets
  app_api --> plugins
  app_api --> updates
  app_api --> restore
  app_api --> benchmark
  app_api --> harness
  app_api --> monitor
  web --> app_api
  web --> web_api["web/api/v1"]
  server["apps/server"] --> web
  server --> web_api
  server --> app_api
```

There are no cycles. `restore` depends only on `core`; participant providers depend on `restore/api/v1`, never the reverse. `app/api/v1` depends only on module API contracts and deliberately does not depend on `web/api/v1`; `web` depends on the façade, and the executable composition root depends on the finished packages. The server may also wire every runtime package because no library imports `apps/server` or `apps/radctl`.

Mermaid diagrams are documentation only; CI uses the package manifests and source imports as its source of truth.

## 7. CI forbidden-import and ownership checks

The dev/CI-only `tools/architecture_check` package checks the real workspace rather than merely validating this document. It runs before the normal compiler/test gates and exits nonzero with a file, line, module, and forbidden target when a rule fails.

It performs these checks:

1. Builds the package/import graph from `workspace.blood`, `package.blood`, and source imports; topologically sorts it and fails on cycles.
2. Requires every domain module to have an `api/v1` package, README, runtime, fake package, migrations directory, and contract tests.
3. Rejects production imports of another module's runtime, fake package, migrations, or executable. Test-only fake dependencies are allowed only in tests/`test_deps`.
4. Rejects every production dependency edge not allowed by the module table, including direct web imports of domain APIs.
5. Rejects cross-module SQL references. Each migration may reference only its own `<module>_*` tables and ledger; cross-module foreign keys, joins, and direct queries fail. A whole-database backup in restore is an image operation, not permission to query another module's tables.
6. Rejects unversioned API packages and accidental import of `apps/server` or `apps/radctl` by a library.
7. Uses Blood itself (or data-in-Blood), not a Python or Node runtime dependency, for the checker. CI then runs `blood check` and `blood test`; the eventual `make verify` gate also runs contract, property, fault-injection, and no-GPU tests.

The checker exists and passed as part of the Phase 8 offline `make verify` gate; this does not imply that the remaining production gates have passed.

## 8. Test and release gates carried forward

Phase 0 was a conditional Blood go, not a production go. The release-gate checkpoint preserves the approved Option B presentation design, existing web route IDs, CLI behavior, and acyclic package boundaries. The exact remaining production gates are:

- Pin a deliberately matched Blood compiler and standard-library store, run native full suites, and resolve the compiler/std-store mismatch.
- Complete application-level HTTP/SSE/WebSocket, reverse-proxy, and real Radiance integration tests; loopback probes do not prove those integrations.
- Compose and validate a real application SQL pool and live restore participants, health-gate, and artifact adapters. The native SQLite adapter exists in explicit opt-in mode; validate configured-reader `Busy` behavior, failure atomicity, and the required `503fdf0a4da293164a253af5737c35bdd399e58b` source pin before production promotion.
- Compose and validate live Hugging Face, gateway transport/hash, plugin native/rad-info, update release/artifact/platform/restore/health, BetterBench subprocess, and harness CLI/network/systemd adapters.
- Validate Radiance, ROCm, AMD GPU, plugin ABI, model requests, concurrent writers, retention, and power-loss recovery on the supported host baseline; this environment has no exposed KFD/DRI hardware.
- Test the reverse proxy, HTTPS, real browser interactions, streaming/cancellation, accessibility, and untrusted report rendering; no browser E2E is claimed.
- Choose and test glibc/musl packaging and audit `libargon2` deployment packaging; no portable packaging or production approval is claimed.
- Run clean-install/upgrade tests and the full production suite, then obtain user approval for promotion to `main`.
