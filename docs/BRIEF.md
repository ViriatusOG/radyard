# Build brief: Radyard — a web frontend for the Radiance inference server

You are a senior systems engineer. You will build a self-hosted web frontend that manages Radiance, an inference server for AMD GPUs. Save this file as `docs/BRIEF.md` in the repository and re-read it at the start of every session.

## 0. Working rules

1. **Do not guess.** Blood, Radiance and radiance-ktq are new and change quickly. Your training data about them is missing or wrong. Read the sources before writing code.

2. Work in the phases in section 9. **Stop at the end of each phase**, report what passed and what failed, and wait for approval.

3. Never say something works unless you ran it. Paste the command and its result.

4. If a requirement cannot be met (a missing Blood feature, an unknown Radiance API), say so and propose options. Do not fake it or stub it silently.

5. Keep `docs/STATE.md` current: what is done, what is next, decisions and why.

6. Ask before running any install script, using sudo, or deleting data.

## 0.1 Repository, branching, and versioning rules

- **GitHub repository:** `https://github.com/ViriatusOG/radyard`.
- **Two-branch workflow:**
  - `main` is the production-ready branch only. Never push or force-push directly to `main`.
  - `next` is the testing/integration branch. Do all phase work, commits, and pushes here.
  - Promote `next` to `main` only after `make verify` passes and the user approves the phase/release.
- **Versioning:** use Semantic Versioning 2.0 (`MAJOR.MINOR.PATCH`). Tag production releases on `main` (`v0.1.0`, `v0.2.0`, etc. during pre-release; `v1.0.0` when production-ready). Do not bump release tags on every `next` commit. For test builds on `next`, use pre-release identifiers such as `v0.3.0-next.1+g<shortsha>`.
- Keep internal module interface versions (`api/v1`) and SQLite migration numbers separate from the app release version.
- **App updater default:** keep app updates configurable and pointing to `https://github.com/ViriatusOG/radyard`, or disabled until the first tagged release exists.

## 1. Read first (Phase 0)

**Radiance is no longer on Codeberg.** Use only the two `git.stilldeadco.de` repositories below. The READMEs, docs, scripts and changelog may still point to Codeberg: ignore those links, and report any build step that tries to fetch from there.

Clone these and read them locally:

* Radiance source: `https://git.stilldeadco.de/radiance/radiance-ro.git`

  * `README.md`, `docs/GUIDE.md`, `docs/MULTIMODEL.md`, `docs/PREPARING_YOUR_RIG.md`, `docs/PLUGIN.md`, `docs/TOOLS.md`, `build.sh`, `CMakePresets.json`, `deploy/compose/*.radiance.yaml` (for model settings only), `dashboard/`

  * This is a read-only copy of the old repository, updated by hand. On 2026-12-28 `main` = `9de96b5faed1`, version 2.14.0, 56 tags. Check the current state when you clone; newer releases may appear.

* Plugin: `https://git.stilldeadco.de/ktquant/radiance-ktq.git`

  * `README.md`, `docs/BUILD.md`, `radiance-target.json`, `model-catalog.json`, tags and releases

  * Its `main` branch targets Radiance 2.14.0 (ABI 54), which matches this engine. Use a KTQ tag or release built for 2.14.0, and confirm the ABI in `radiance-target.json`.

* Keep a local mirror clone and release files of both, so a rebuild works if the host goes offline.

* Blood: `https://github.com/anomalyco/blood`

  * `skills/blood/SKILL.md`, then `blood guide`, `blood guide std`, `blood guide packages`, `blood guide ffi`, `blood guide effects`, `blood guide testing`

Deliverable: `docs/FINDINGS.md` covering

* the Radiance admin and HTTP endpoints that exist (check `/admin/fleet`, `/admin/reload`, `/admin/reload/check`, `/health`, `/metrics`, `/stats`), and who is allowed to call them;

* the configuration keys in `radiance.yaml` and which ones can be hot reloaded;

* what the built-in dashboard already does, so we do not rebuild it without reason;

* how plugins are discovered (`RADIANCE_HOME`) and how ABI compatibility can be checked (`rad-info --plugins`);

* which Blood packages cover HTTP, SSE, WebSocket, SQLite, JSON, YAML, subprocesses and FFI, with a small working test for each;

* Blood's `ui.web` (WebAssembly via `wasm-ld`): build a small test page with a form, a copyable text field and a table. Verify it builds without pulling in desktop `pkg/ui` dependencies (Vulkan, `wgpu-native`, Wayland/XCB), and check how well it supports text selection/copying, YAML diffs, untrusted HTML report viewing and browser E2E testing. If `ui.web` hits blockers for an admin dashboard, propose server-rendered HTML from Blood (e.g. HTMX + minimal embedded JS/CSS) with zero Node/npm build step;

* a clear **go / no-go** recommendation on Blood with evidence. If Blood fails the go/no-go (for example, FFI to `libargon2`, SSE/WebSocket proxying, or static/portable linking is not viable), stop and propose a fallback language (such as Rust or Go) with trade-offs.

## 2. Target system

* Host: Linux server, release 26.10. It must also run on older releases and keep working after OS updates.

* Do not assume the distribution, CPU or GPUs. In Phase 0, detect them on the host (`/etc/os-release`, `lscpu`, `rocminfo` or `/sys/class/kfd`), record them in `FINDINGS.md`, and ask me to confirm them and which older releases to support.

* Detect GPUs at runtime; never hard-code the model, count, order or IDs.

* The only host requirements should be: an `amdgpu` driver, the ROCm version Radiance needs, git, CMake 3.21+, Ninja and systemd. No Docker anywhere in this project.

## 3. Surviving OS updates

* **Radiance is built from source and runs natively. Do not use Docker:** testing showed a performance loss with it.

* Build each version with its own `-DCMAKE_INSTALL_PREFIX` (for example `/opt/radiance/<commit>`), set at first configure, because the plugin search path is compiled in from it. Never build over the running version. A `current` symlink selects the active one, and a systemd service runs it.

* ROCm is a host dependency, so pin it: install a specific version under its versioned path, set `ROCM_PATH` explicitly, and hold those packages so routine OS upgrades cannot change them. In Phase 0, check which ROCm versions this Radiance release supports and whether AMD supports them on the detected OS. Report any gap before building.

* A ROCm, compiler, kernel or `amdgpu` change is an update of its own: snapshot first, rebuild, health check. The app cannot roll back host packages by itself, so document the manual steps.

* Record a performance baseline after the first build and compare after every rebuild.

* The frontend ships as a self-contained binary. Static link if Blood supports it; otherwise build against the oldest supported glibc and bundle what is needed. Test this; do not assume.

* No dependence on distro Python, Node or system libraries beyond those listed in `docs/DEPENDENCIES.md`.

* A `preflight` command checks the kernel driver, `/dev/kfd`, render group IDs, ROCm and compiler versions, disk space and CPU features. It runs at startup and reports clear errors. The web UI must still start when the GPU check fails.

* All state lives under one configurable data directory.

## 4. Architecture

Separate Blood packages in one workspace. Each module has:

* a small, versioned public interface in its own `api` package;

* no imports of another module's internals;

* its own database tables and migrations (no cross-module table access);

* an in-memory or simulated implementation for tests, swapped in with Blood effects (`needs` / `provide`);

* a `README.md` and contract tests for its interface.

Modules talk through these interfaces and a typed internal event bus. A change inside one module must not require edits elsewhere. Add a check to CI that fails on forbidden imports.

| Module | Responsibility |
| ----- | ----- |
| `core` | config, logging, errors, event bus, job queue |
| `auth` | users, roles, permissions, sessions, audit log |
| `gateway` | client-facing API proxy, API keys, quotas, usage records |
| `engine` | the only module that talks to Radiance, its systemd service and its build |
| `models` | Hugging Face search and downloads, local model library |
| `presets` | per-model settings, generation of `radiance.yaml` |
| `plugins` | out-of-tree plugin install, compatibility, updates |
| `updates` | app and engine updates |
| `restore` | snapshots, rollback, health gates |
| `benchmark` | speed tests with BetterBench, results history, comparisons |
| `harness` | install, run, update and restore agent harnesses and their plugins |
| `monitor` | GPU, VRAM, temperature, throughput, engine logs |
| `web` | the UI (Blood `ui.web` WebAssembly, or server-rendered HTML from Blood if Phase 0 finds blockers; zero Node/npm build step); uses only the public app API |

Before coding, write `docs/ARCHITECTURE.md` with the interfaces and a dependency graph with no cycles.

### 4.1 UI design mockups (before coding `web`)

Before writing any application code, create **2–3 distinct, clickable design mockups** as standalone static HTML/CSS files under `docs/mockups/` (no backend, no build step, no Node/npm, realistic placeholder data). Each mockup must cover the core workflows so I can compare layout, density and visual style side by side:

* main dashboard (multi-GPU cards, VRAM/temp/power, loaded models and engine status);

* models & presets view (Hugging Face search/library plus preset editor/YAML diff);

* updates & restore points view (engine + plugin compatibility set and one-click rollback);

* API keys / "connect an app" view.

Summarize the trade-offs of each option (navigation style, information density, dark/light theme, suitability for `ui.web` vs. server-rendered HTML) and **stop until I choose one** or request changes. Record the approved design in `docs/DESIGN.md`.

## 5. Features

### 5.1 Models

* Search Hugging Face, show files, size, licence and format (`.rad`, GGUF, checkpoint directory).

* Downloads are queued, resumable, pinned to a commit revision, and checksum-verified. Reject path traversal in file names.

* Gated models: per-user or server Hugging Face token, stored encrypted, never logged.

* Before download, show whether it is likely to be supported (architecture, format, plugin needed) and whether it fits in disk and VRAM. Label estimates as estimates.

* Library view: size on disk, which presets use a model, safe delete.

### 5.2 Presets

* Named presets per model, with a form generated from a typed schema of Radiance keys (context length, TP width, cards, sampling defaults, drafter, parking, VRAM headroom, plugin options), plus a raw YAML view.

* Clone, compare, import, export, version history.

* Validate before applying: `radiance --check` and `/admin/reload/check`. Show the diff, then hot reload where possible and restart only where needed.

* Ship starting presets from Radiance `deploy/compose/*.radiance.yaml` and radiance-ktq `examples/`.

* Never overwrite hand edits silently.

### 5.3 Users and permissions

* Local accounts. Roles: `admin`, `operator` (models and presets), `user` (use models), `viewer`. Permissions are individual and can be limited to specific models.

* Deny by default. Enforce on the server for every route, not only in the UI.

* First-run setup creates the first admin with a one-time token. No default password.

* Audit log of logins, permission changes, downloads, updates and restores.

### 5.4 API provisioning for other apps

* Radiance listens on localhost only. Other apps connect through `gateway`.

* Issue per-app API keys: shown once, stored hashed, with expiry, revocation, allowed models, rate limit and concurrency limit.

* Pass through the OpenAI, Anthropic, rerank, embeddings, audio and image routes, including streaming (SSE) and WebSocket. Cancel upstream work when the client disconnects.

* Usage per key and per user. Do not store prompts or responses unless an admin turns it on.

* A "connect an app" page with copyable base URL, key and `curl` examples.

### 5.5 Plugins

* Sources are Git or Forgejo repositories the admin adds, with radiance-ktq preconfigured.

* Plugins are native `.so` files that run inside the engine, so installing one is **admin only**, from trusted sources, with checksum verification. State this in the UI.

* Each version installs into its own directory; activation changes `RADIANCE_HOME`. Never modify files inside an installed Radiance version.

* Release tarballs when they match the GPU target; otherwise build from source natively against the installed Radiance version. Prefer a source build if a tarball was built against a different ROCm or glibc.

* Check the plugin's Radiance version and ABI against the engine **before** activating. Run `rad-info --plugins` in the candidate setup.

### 5.6 Updates

* Separate updaters for the app, the engine and each plugin, with release notes, manual approval by default, and optional scheduled checks.

* **Engine and plugins are one compatible set.** Radiance's plugin ABI changes often. If an engine release has no matching plugin release, keep the current set and say why. Never leave an incompatible mix active.

* Engine releases: Git tags from a configurable repository URL, defaulting to `https://git.stilldeadco.de/radiance/radiance-ro.git`, built from source into a new versioned prefix. That copy is updated by hand, so releases may arrive late: show the date of the last source change next to the update status. An admin can change the URL if the project moves. Verify that any new source continues the existing commit history, and warn if it does not.

* Plugin releases: from the radiance-ktq repository above, limited to releases that match the installed engine's ABI. A newer release for a newer engine is shown as blocked, with the reason.

* App releases: from a configurable repository URL (disabled by default until configured by an admin), verified by checksum and signature.

* Flow: download, verify, snapshot, apply, health check, then commit or roll back automatically.

* Health check: engine starts, `/health` passes, plugins load, and one short real request to each pinned model returns a valid response.

### 5.7 Restore points

* Harness snapshots are described in 5.12.

* A snapshot holds: app version, engine source commit and its installed build directory, ROCm, compiler and kernel versions, plugin versions and files, generated and hand-written config, presets, and a consistent database backup. Run SQLite in WAL mode and create database backups with `VACUUM INTO` (or the SQLite online backup API), never raw file copies. Model weights are referenced by revision, not copied.

* Automatic before every update and config apply; manual on demand. Mark "last known good". Configurable retention that never deletes the last known good one. Do not prune installed builds or plugin files that a snapshot needs.

* Restores are atomic and survive power loss part way through.

* A separate small command, `radctl restore`, must work over SSH when the web app will not start.

* The app updater keeps the previous binary and uses a symlink switch plus a systemd health watchdog to revert.

### 5.8 Also include

Live GPU and throughput dashboard, engine log viewer, a chat playground that respects permissions, and backup export and import.

### 5.9 Load and unload models

* Load and unload any configured model from the UI and the API, without restarting the app or disturbing other loaded models. Find Radiance's own mechanism in `docs/MULTIMODEL.md` and the admin routes; do not restart the engine unless there is no other way, and say so if so.

* Show each model's state (unloaded, loading with progress, loaded, parked, unloading, failed), its cards, VRAM used and active requests.

* Before loading, check that it fits. If it does not, show what would need unloading and ask. Never evict a pinned model silently.

* Unload waits for active requests by default, with an admin option to force.

* Options per model: load at startup, keep pinned, unload after idle time, load on first request.

* Loading and unloading need their own permission.

### 5.10 Multiple GPUs

* Support any number of cards, including a mix of models and VRAM sizes, identified by a stable ID (PCI address), not by index alone.

* Choose cards per model. Support several models on separate cards at once, several on one card, and one model split across cards (tensor parallel).

* Offer only the split widths that the engine and the model's plugin both support, and explain why others are unavailable.

* Show VRAM, temperature, power, utilisation and loaded models per card.

* A missing or failed card disables only the presets that need it.

* Test with fake inventories of 1, 2, 3, 4 and 8 cards, including mixed sizes.

### 5.11 Speed tests (BetterBench)

* Source: `https://github.com/GGZ14/BetterBench` (Apache-2.0). Read its current README, releases and `docs/METHODOLOGY.md` first; verify every flag with `--help`.

* Run it unmodified in its own virtual environment, using a pinned standalone Python (not the distro's) and numpy, with a pinned release, called as a subprocess. Do not rewrite it in Blood. Disable its update check; updates go through `updates` and are covered by restore points.

* From the UI, pick a model and one or more presets, the phases (decode, prefill, concurrency) and quick or full passes.

* A tuning queue runs presets one after another: load, warm up, benchmark, unload, next. Afterwards restore the models that were loaded before.

* Benchmarks need quiet GPUs: warn which users and models are affected, require confirmation, block new requests on the cards under test, and allow cancel.

* Attach to every run, using `--note`: preset version, engine commit, plugin version, model revision, cards, tensor parallel width and power limit.

* Keep `results.json` and the HTML report. History, charts and side-by-side comparison in the UI. Treat reports as untrusted content when serving them.

* Sequential preset runs are not paired, so label small differences as possibly noise and offer repeat runs. Use `betterbench ab` only when both endpoints can be loaded at once under equal conditions.

* Never compare runs with different corpus versions without a clear warning.

* Test with a fake OpenAI-compatible server.

### 5.12 Agent harnesses

Support DeepSeek Harness (`https://github.com/deepseek-ai/deepseek-harness`), microPi (`https://github.com/Code000-211/microPi`) and more added later. Both change fast. Read their current READMEs, branches and releases first; do not rely on examples from memory.

**Independence**

* A harness is a separate program. Never import, vendor or patch its code. Talk to it only through its CLI, config files and network API.

* Each harness has an **adapter**: a versioned manifest plus a small program or script covering detect, install, configure, start, stop, health, version, list releases, update, plugin operations, snapshot and restore.

* The UI is generated from what the adapter declares. Updating a harness, or adding one, must not change frontend code. Adapters are updated separately from the app. A test adds a fake harness with no app rebuild.

* A broken harness or adapter is shown as failed and affects nothing else.

**Install and update**

* Each version goes into its own directory with its own pinned runtime (for example Node). Never use `sudo npm -g` or the distro's runtimes. A symlink selects the active version.

* Updates are staged beside the running version, health checked (a real request through `gateway`, including a tool call), then activated, or discarded on failure.

* Disable each harness's self-update. For microPi, `pi-bolt update` would overwrite it with Pi-Bolt.

* Check how microPi is currently distributed (release or source build) and follow that.

**Plugins and extensions**

* DeepSeek Harness: use `dsh plugin --profile <name> add|update|remove`, pin versions or commits, and keep the profile's `cordis.patch.yml` and lockfile under version history.

* microPi: extensions may be compiled into the executable, so a change can need a rebuild. Treat the build and its extensions as one unit.

* Show compatibility between plugin and harness version where it can be determined, and say "unknown" otherwise.

**Connecting to models**

* Each harness gets its own `gateway` API key, limited to chosen models, and its config is generated from the loaded models.

* Test model discovery, streaming, tool calls and the `developer` message role. Fix gaps with harness config or an optional per-key `gateway` setting, never by patching the harness.

**Restore points**

* Snapshot before every harness or plugin change: the installed version, runtime, plugins, lockfiles, configs and adapter version.

* Restore one harness without touching the others, Radiance or the app. `radctl restore` must handle this too.

* Back up sessions and user data separately. A version rollback must not delete newer sessions; if the older version cannot read them, warn and keep a copy.

**Safety**

* Harnesses and their plugins run commands and code. Run each as its own unprivileged user under systemd sandboxing, with access only to approved workspace folders and never to the app's data or keys.

* Installing harnesses and plugins is admin only. Using a harness is a separate permission, because it amounts to running commands on the server.

* Harness web interfaces stay on localhost and are reached only through the authenticating reverse proxy.

## 6. Security

Blood is early pre-alpha and its cryptography and TLS are unaudited. Therefore:

* TLS is terminated by a reverse proxy (Caddy, a pinned binary run by systemd). The app does not serve TLS itself.

* Password hashing uses argon2id from an audited C library (`libargon2`) through Blood FFI, isolated in one small package. Random tokens come from the kernel. Do not use Blood's crypto for security decisions. If FFI cannot do this safely, stop and ask.

* Secure, HttpOnly, SameSite cookies; CSRF protection; login rate limiting.

* Controlling services needs privilege. Allow the service user to manage only the Radiance units (narrow polkit rule), from a fixed list of operations in `engine`, never built from user input. Builds run as an unprivileged user.

* Run as a non-root service user. Bind to localhost by default.

## 7. Blood rules

* Pin one exact compiler and package version (`BLOOD_VERSION` plus lockfile). There is no backward compatibility before 1.0, so upgrading Blood is its own task with a full test run.

* Grant packages only the capabilities they need.

* After each edit run `blood check` and `blood test`.

* Verify every API against `blood guide` or the package source before using it.

## 8. Tests

* Unit tests in every module; contract tests for every interface.

* A **fake Radiance server** and a fake Hugging Face server so tests need no GPU or internet.

* Property tests for permissions, config generation and path handling.

* Model checking with Blood's `verify` library for the update and restore state machine: no reachable state leaves an incompatible set active or loses the last known good snapshot.

* Fault injection: disk full, killed download, power loss mid-update, bad checksum, engine crash loop, broken plugin, failed migration.

* End-to-end browser tests for setup, login, download, preset apply, key creation, update and restore. Browser test runners (such as Playwright) are dev/CI-only and must never be a runtime or build dependency on the target server.

* Permission test matrix: every route against every role.

* A clean-install and upgrade test on each supported OS release.

* A separate, opt-in hardware test suite for the real GPUs.

* `make verify` runs everything that needs no GPU. A phase is complete only when it passes.

## 9. Phases

 0. Research and `FINDINGS.md`. Include a go / no-go on Blood with evidence.

 1. Architecture, interfaces, **UI design mockups** (`docs/mockups/`, stop for my approval before coding), workspace skeleton, CI, fakes.

 2. `core`, `auth`, `web` shell (implementing the approved `docs/DESIGN.md`), first-run setup.

 3. `engine` (including load, unload and multiple GPUs), `monitor`, preflight.

 4. `restore` and `radctl`. (This comes before any updater.)

 5. `models` and `presets`.

 6. `gateway` and API keys.

 7. `plugins` and `updates`.

 8. `benchmark` (BetterBench).

 9. `harness` with DeepSeek Harness first, then microPi.

10. Playground, backup, hardening, install guide.

Each phase ends with: passing tests, updated docs, a git commit, and a short report listing known gaps.

Start with Phase 0 now.
