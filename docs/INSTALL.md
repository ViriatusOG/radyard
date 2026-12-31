# Installing Radyard

Status: pre-release integration documentation for the release-gate checkpoint on `next`. Radyard is not yet a production release or an approved production deployment. The commands below use Blood 0.0.26 and external compiler/package caches; no Docker, Node, or npm runtime is required.

## 1. Supported host baseline

The preferred supported baseline, subject to hardware validation, is:

- Ubuntu **24.04.5 LTS** with the HWE **7.0** kernel.
- AMD `amdgpu` driver and **ROCm 10.1.0**, installed under a versioned path such as `/opt/rocm-10.1.0`.
- An AMD GPU supported by the selected Radiance release, with `/dev/kfd` and render devices visible to the service user.
- x86_64 Linux for the pinned Blood archive used by CI. Other architectures require a separately validated Blood/toolchain package.

Ubuntu 24.04.4 with ROCm 7.2.4 is a conservative alternative for the hardware covered by that matrix. Ubuntu 26.10 is experimental: the cited AMD matrices do not list it for Radiance 2.14.0's documented ROCm versions. Pin and hold the ROCm, amdgpu, kernel, compiler, and Radiance packages; routine OS upgrades must not silently change the engine ABI or runtime identity.

The host also needs git, CMake **3.25 or newer** (the actual Radiance preset requirement), Ninja, a C++20 host compiler, ROCm clang for device code, systemd, and audited `libargon2` runtime/development files. Radiance and native plugins are built and installed natively; Docker is not used.

## 2. Compiler and source pins

| Component | Pin / requirement |
|---|---|
| Blood compiler | **0.0.26**; CI archive SHA-256 `48d8559540831112ae35d5699db990eec5176566eee8e3ac29505fd34e62c1e6` |
| Blood HTTP/HTML/TLS source/dependency revision | `bf43f73334455d91990298cf84261002121e2ac1` |
| Native SQLite restore source/dependency revision | `503fdf0a4da293164a253af5737c35bdd399e58b` |
| Blood standard-library store | vintage `33f2e756` reported by the validated 0.0.26 archive |
| Native build tools | Clang **16+** and `wasm-ld`; the validated research setup used Clang/LLD 22.1.8 |
| Radiance baseline | **2.14.0**, commit `9de96b5faed138c869a36611e8f269d229454c4c`, plugin ABI **54** |
| radiance-ktq baseline | `ktq-2.14.0-r0.7.16`, commit `e0ac0dfb6d2efb089a23fad33bab7986038bdb35` |

`workspace.blood` selects Blood toolchain 0.0.26. `package.lock` pins the external HTTP/HTML/SQL/TLS packages; native SQLite restore requires the `503fdf0a4da293164a253af5737c35bdd399e58b` entries for `bsqlite`, `sql`, and `sql.sqlite`. Keep `BLOOD_CACHE_DIR`, `BLOOD_DB`, and `BLOOD_PKG_CACHE` outside the checkout so generated compiler state does not become project state. The verification commands are run with `BLOOD_OFFLINE=1` and `BLOOD_TOOLCHAIN_AUTO=0` after the locked packages have been fetched once.

The native restore commit is published on `ViriatusOG/radyard-sqlite-restore`, and the SQL dependency URLs use that fork because upstream push access to `anomalyco/blood` was denied. The fork is public, and an unauthenticated clean fetch with a fresh cache verified all eight dependencies; hosted CI execution remains pending. The local canonical cache is only a verification aid, not a published release pin.

### Install on a server

```sh
curl -fsSL https://raw.githubusercontent.com/ViriatusOG/radyard/next/setup.sh | sudo bash
```

[`setup.sh`](../setup.sh) needs Ubuntu 24.04 or newer on x86-64. It checks every requirement first, by version and, for compilers, by compiling a small file. Then it installs the missing packages, builds Radyard, and adds the services `radyard`, `radyard-worker` and, if it sets up the engine, `radyard-engine`. Everything goes in `~/radyard` of the account that used sudo, or in `/opt/radyard` with an account of its own when root ran it. At the end it prints how to open the site and the setup code. To pass an option, put it after `bash -s`:

| Option | What it does |
|---|---|
| `install --check` | Shows what is there and what would be added, and changes nothing |
| `install --dir PATH` | Uses another folder |
| `install --data PATH`, `--fresh` | Uses a certain Radyard data folder, or ignores the ones it finds |
| `install --no-engine` | Leaves Radiance out |
| `install --engine-url http://127.0.0.1:8000` | Uses a Radiance that runs already |
| `install --build-engine` | Builds a separate Radiance although one is running |

Radyard data that is already on the server, from `install.sh` or from the [manual host layout](HOST.md), stays where it is and is used. Copies of its main files go to `before-setup` inside it. If Radyard still runs in a terminal, the script asks you to stop it first.

**ROCm** is never installed, upgraded or removed. The script stops if installing a package would touch it. Without ROCm and its developer files, the script leaves Radiance out.

**Radiance** 2.14.0 is built from its [pinned commit](#2-compiler-and-source-pins) for the GPUs that ROCm reports. If one runs already, Radyard connects to it instead and leaves it alone. Loading presets from Radyard needs an engine that Radyard manages, so it doesn't work with that one.

Afterwards there is a `radyard` command: `status`, `code`, `logs`, `restart`, `reset-password NAME`, `restore-backup FILE` and `uninstall`. Use it with sudo. To update, run the install command again.

#### Uninstall

```sh
sudo radyard uninstall
```

It removes the services, the programs, the engine it built and the packages it added. A package stays if other software needs it now or you have installed it yourself since. Packages that were there before are never removed. Ubuntu may have updated a few of those, such as `libc6`, to install the others. They keep the newer version.

Accounts, presets, API keys and downloaded models stay in the `data` folder, and installing again picks them up. To delete them too, add `--delete-data`. That cannot be undone. Data that was there before the first install is never deleted.

The record of what was added is in `/var/lib/radyard-setup`, with the log `install.log`.

### Quick user install

Run `./install.sh` from the repository root for a user-local install. The script builds `preflight`, `radyard-server`, and `radctl` into `$HOME/.local/bin` and creates `$HOME/.local/share/radyard` for runtime data. It does not use sudo, Docker, Node, or npm, and it does not start the server automatically.

```sh
./install.sh
# Or select explicit paths:
./install.sh --prefix "$HOME/.local" --data-dir "$HOME/.local/share/radyard"
```

The first run fetches locked packages. Use `--offline` with an already populated cache, `--blood PATH` to select a specific Blood executable, and `ARGON2_LIB_DIR` when libargon2 is installed outside the system linker paths. Run `./install.sh --help` for all options. The script prints the exact `RADYARD_PREFLIGHT_BIN`, `RADYARD_DATA_DIR`, and server commands to use after installation.

When run from a research checkout, the script also detects the validated repository-local Blood, Clang/LLD, and Argon2 paths automatically.

The installer was verified with a full offline installation into a temporary prefix. All three binaries built successfully, installed `radctl` reported its expected volatile status, and the installed server returned health 200 with a dashboard 303 redirect.

## 3. Data directory and service identity

Run Radyard as an unprivileged service user. A conventional layout is:

```sh
sudo install -d -o radyard -g radyard /var/lib/radyard
sudo install -d -o radyard -g radyard /var/cache/radyard
```

Set `RADYARD_DATA_DIR=/var/lib/radyard` or another private absolute directory for account storage and the preflight disk check. Use one server per directory. The installer creates new directories with owner-only access. Check existing permissions before upgrading. Keep `accounts.json` private, and [back it up](#6-backup). If the file disappears, setup opens again and asks for a new code from the server's console. If the file cannot be read or decoded, startup fails. Restore the original file before restarting.

 Database, plugin, harness, and backup destination paths supplied to the application must be absolute paths under the service user's writable storage; the restore import contract rejects unsafe paths. Default app composition roots use volatile/in-memory domain runtimes, so setting this variable does **not** claim that all state is durable or that migrations have been applied. Restore durable composition is separately opt-in with `RADYARD_RESTORE_DURABLE=1`; the public `RestoreInitializer` creates and recovers the journal before `DurableRuntime` loads. `RADYARD_RESTORE_JOURNAL` and `RADYARD_RESTORE_ARTIFACT_ROOT` can override the default paths below `RADYARD_DATA_DIR`. Native SQLite mode additionally requires `RADYARD_RESTORE_SQLITE=1`, `RADYARD_RESTORE_SQLITE_DATABASE` for the dedicated live pool, and `RADYARD_RESTORE_SAVED_IMAGE` for a distinct saved standalone image source. Other domain runtimes remain volatile.

## 4. Localhost, reverse proxy, and TLS

The web server listens on `http://127.0.0.1:8080`. Radiance's cleartext loopback transport defaults to `http://127.0.0.1:8000`; set `RADIANCE_URL` when the engine uses another loopback endpoint. The application does not claim to terminate TLS itself.

Use an authenticating reverse proxy such as a pinned Caddy installation managed by systemd to terminate TLS and forward to loopback. For example:

```caddyfile
radyard.example.com {
    reverse_proxy 127.0.0.1:8080
}
```

Use HTTPS in production because the session and CSRF cookies are `Secure; HttpOnly; SameSite=Lax; Path=/`. The proxy must preserve the Host header and forward the request body without buffering unbounded backup uploads. Do not expose the Radiance admin API or harness web interfaces directly to the internet.

### Other apps

An app on the same machine uses `http://127.0.0.1:8080/v1` and an API key. For an app on another machine, keep Radyard on loopback and choose one of these:

- An SSH tunnel for one computer: run `ssh -N -L 8080:127.0.0.1:8080 user@server` there, and give the app `http://127.0.0.1:8080/v1`.
- The HTTPS reverse proxy above for several: give the app `https://radyard.example.com/v1`. This also exposes the sign-in page. To publish only the app routes, proxy just `/v1/*`.

Finish first-run setup before you put a proxy in front. Setup needs the code from the server's console, so a stranger cannot take the server, but there is no reason to expose the page. The proxy must pass `Authorization` or `X-Api-Key` on, must not buffer replies, and needs a read timeout above ten minutes, because an engine that loads a model first can stay silent for a long time.

Apps send the engine's own JSON. Radyard checks the key, the owner's access, the `model` and the key's limits, then passes the body on unchanged and streams the reply back. It accepts bodies up to 32 MiB and 64 replies at once. It does not serve WebSocket, audio, image, file or `/v1/responses` routes, or browser pages from other sites. Naming a model that is not loaded makes the engine load it, so limit each key to the models its app needs.

Usage counters record the time, key, model, sizes and token count, never the prompt or the reply. They stay in memory, so a restart resets daily limits. A day runs from midnight to midnight UTC. A key with a last day stops at the end of that day, also in UTC. Token counts come from the engine when its reply includes them and are estimated otherwise.

## 5. Build and verification

Set absolute tool paths and external caches, then run the no-GPU gate from the repository root:

```sh
export BLOOD=/path/to/blood-0.0.26
export BLOOD_CC=/path/to/clang
export BLOOD_WASM_LD=/path/to/wasm-ld
export BLOOD_CACHE_DIR=/path/outside/checkout/blood-cache
export BLOOD_DB=/path/outside/checkout/blood-db
export BLOOD_PKG_CACHE=/path/outside/checkout/blood-pkgs
export BLOOD_OFFLINE=1
export BLOOD_TOOLCHAIN_AUTO=0

# Fetch locked packages once when the external cache is empty; later checks are offline.
unset BLOOD_OFFLINE
"$BLOOD" pkg fetch
export BLOOD_OFFLINE=1

make check-tools architecture-check blood-check blood-test
```

Build the standalone programs into a directory outside the source tree:

```sh
mkdir -p /tmp/radyard-build
"$BLOOD" --db "$BLOOD_DB" build --offline radyard.preflight.main -o /tmp/radyard-build/preflight
"$BLOOD" --db "$BLOOD_DB" build --offline radyard.server.main -o /tmp/radyard-build/radyard-server
"$BLOOD" --db "$BLOOD_DB" build --offline radyard.radctl.main -o /tmp/radyard-build/radctl
```

If `libargon2` is not installed system-wide, supply its library directory through `LIBRARY_PATH` and `LD_LIBRARY_PATH` at build and run time. Run the server with the preflight binary explicitly selected:

```sh
export RADYARD_PREFLIGHT_BIN=/tmp/radyard-build/preflight
export RADYARD_DATA_DIR=/var/lib/radyard
/tmp/radyard-build/radyard-server
```

The server executes preflight before starting HTTP. On Apple Silicon, preflight allows the web frontend with a warning. Connect it to Radiance via a trusted local endpoint such as a loopback tunnel to a Linux host. Host failures block startup with exit code 2; GPU-only failures are reported but do not prevent the web process from starting. `GET /health` is public and returns `ok`; the dashboard redirects to first-run setup until an administrator is created.

### First-run setup

Until there is an administrator, Radyard prints a setup code in its terminal or service log at every start:

```text
Setup code: ...
```

The setup page asks for it. The code works once, for 24 hours, and only until Radyard restarts. The page never shows it.

### Locked out

An administrator can set a new password for anyone else under **Settings → Users and workspaces**. If no administrator can sign in, run the server program with `reset-password` on the server, as the account that runs Radyard and with the same `RADYARD_DATA_DIR`:

```sh
export RADYARD_DATA_DIR=/var/lib/radyard
radyard-server reset-password USERNAME
```

Without a name it lists the accounts. It prints a new random password, which works from the next sign-in and ends that account's sessions. Radyard can keep running. Nothing on the web can start this, so it needs access to the data directory.

## 6. Backup

An administrator can download accounts, presets and API keys as one file under **Settings → Backup**, after entering their own password. Model files, Radiance's configuration, logs and project folders are not in it. The file holds password hashes and key hashes, not the passwords and keys themselves. Keep it private: someone who has it can try to guess weak passwords.

A backup can only be put back on the server, as the account that runs Radyard:

```sh
export RADYARD_DATA_DIR=/var/lib/radyard
radyard-server restore-backup /path/to/radyard-backup.json
```

The command checks the file and leaves it for the next start, so restart Radyard afterwards. Everything then goes back to the moment of the backup: later accounts, presets and keys are gone, and passwords, keys and accounts that were changed or removed since then work as before. Remove those again. The replaced files stay in the data directory with `.before-restore` at the end until the next restore.

### Snapshot archives

This is a separate feature for restore points, and it does not work in the default server.

Open `/backups` as a user with `ManageRestores`. The page and all backup mutations require server-side permission checks and a valid session CSRF token. Existing route IDs 0–66 are unchanged; backup routes are appended as IDs 67–70.

- **Export** (`POST /backups/export`) downloads a versioned `radyard-backup` JSON archive. The response includes the archive checksum in `X-Radyard-Backup-Checksum`.
- **Inspect** (`POST /backups/inspect`) accepts a padded standard-Base64 archive and validates its format, manifest, paths, entry checksums, metadata, and size without registering a snapshot.
- **Import** (`POST /backups/import`) accepts Base64, an optional expected BLAKE3 checksum, and an absolute saved standalone image source path. A successful import validates and registers a snapshot; it does not claim that the restore has already run. The composed Sqlite pool is the separate restore destination. Use the restore page or `radctl restore` for the separate restore state transition.

The portable archive has a **128 MiB** cap and contains `database.sqlite` and `fragments.json` entries with BLAKE3 checksums. It is an online-backup envelope, not a raw WAL-file copy. The Base64 form is capped at 178,956,972 bytes before decoding. Archive and adapter errors remain typed and are shown as HTTP errors rather than successful fake restores.

The default live server composes `UnsupportedRestoreAdapters`; therefore live export/import can fail with explicit unsupported/persistence errors even though deterministic fake composition tests exercise a complete export → inspect → import → restore round trip. With `RADYARD_RESTORE_DURABLE=1`, the server instead calls `RestoreInitializer.initialize()` before composing `DurableRuntime` with `FilesystemJournal` and `FilesystemArtifacts`. Participant, health-gate, and database-backup boundaries remain explicitly unsupported in that mode. Setting `RADYARD_RESTORE_SQLITE=1` as well selects a dedicated file-backed pool and native `SqliteOnlineBackup`; `RADYARD_RESTORE_SQLITE_DATABASE` and the distinct `RADYARD_RESTORE_SAVED_IMAGE` paths are required to differ. Native restore reads the saved image and replaces the active pool connection through `restore_bytes`, then checks `integrity_check`; it does not raw-copy the live WAL main file. Configured WAL readers return `BackupError.Busy`, and in-memory or older SQLite layers retain `BackupError.Unsupported`.

## 7. `radctl` limitations

`radctl` is a separate SSH administration entry point and does not require the web app:

```text
radctl [--simulated] status
radctl [--simulated] snapshots
radctl [--simulated] snapshot [OPTIONS] DATABASE_PATH
radctl [--simulated] restore SNAPSHOT_ID
radctl [--simulated] rollback
radctl [--simulated] health SNAPSHOT_ID
radctl [--simulated] backup export SNAPSHOT_ID OUTPUT_PATH
radctl [--simulated] backup inspect BACKUP_PATH
radctl [--simulated] backup import BACKUP_PATH DATABASE_PATH [--checksum CHECKSUM]
```

The default composition uses the volatile restore runtime with explicit unsupported participant, health-gate, database-backup, and artifact-store adapters. `--simulated` selects the deterministic in-memory fake and prints a simulated/volatile warning. Portable archive workflows are available through both the web façade and the `radctl backup` commands. Default state does not survive the process, and native `restore_image` remains unsupported in that default mode.

Durable app selection is opt-in with `RADYARD_RESTORE_DURABLE=1`. Blood 0.0.26 restricts `radyard.restore.internal` to the restore package subtree, so the public `RestoreInitializer` service provides the pre-initialization boundary. `FilesystemJournal.initialize()` migrates, loads, recovers, and saves before `DurableRuntime` is provided. Set `RADYARD_RESTORE_JOURNAL` and `RADYARD_RESTORE_ARTIFACT_ROOT` to absolute paths, or use defaults below `RADYARD_DATA_DIR`. Initialization failures produce typed, nonzero results. Fresh-data-directory, reopen, recovery, and tamper tests cover this path; participant, health-gate, and database-backup adapters remain explicitly unsupported in non-SQL durable mode. Native SQLite restore additionally requires `RADYARD_RESTORE_SQLITE=1`, a dedicated `RADYARD_RESTORE_SQLITE_DATABASE`, and a distinct `RADYARD_RESTORE_SAVED_IMAGE`; identical paths fail with `InvalidInput`. The real lockfile and adapter source must pin `503fdf0a4da293164a253af5737c35bdd399e58b`.

## 8. Known production gates

Do not promote this pre-release to `main` until the following are addressed and the complete `make verify` gate plus user approval pass:

- Validate durable app initialization and recovery under real concurrent writers and power loss; deterministic fresh/reopen/tamper tests do not replace host validation.
- Compose and validate live snapshot participants, health-gate, filesystem, artifact, and a real application SQL pool. The native SQLite export/write/verify/restore adapter exists in explicit opt-in mode, but default app roots retain unsupported adapters. Validate configured-reader `Busy` behavior, active transactions, failure atomicity, and the required `503fdf0a4da293164a253af5737c35bdd399e58b` source pin on the production host.
- Validate the 128 MiB backup cap, writer contention, active transactions, power-loss recovery, retention, and real SQLite databases.
- Test the app routes and streaming against a real Radiance server; only a simulated engine was used.
- Compose and test live Hugging Face, plugin native/rad-info, update release/artifact/platform/restore/health, BetterBench subprocess, and harness CLI/network/systemd adapters.
- Validate Radiance, ROCm, AMD GPU, plugin ABI, and model requests on the supported host baseline; this environment has no exposed KFD/DRI hardware.
- Test the reverse proxy, HTTPS, remaining browser workflows, streaming/cancellation, accessibility, and untrusted report rendering.
- Choose and test glibc/musl packaging and audit `libargon2` deployment packaging.
- Run clean-install/upgrade tests and the full concurrent-writer/power-loss production suite.

## Upgrade and browser validation

Use `./install.sh --upgrade` with the same prefix and existing data directory. For a bundled Linux installation, set `ARGON2_LIB_DIR` to the directory containing `libargon2.so.1` and include `--bundle-argon2` on each install and upgrade. Run `make installer-test` to test against temporary storage. Set `BUNDLE_ARGON2=1` for the bundled test.

The development suite requires Node, npm and Chromium or Chrome. Set `RADYARD_TEST_SERVER` to the absolute path of the built binary and `RADYARD_BROWSER_CHANNEL=chrome` to use installed Chrome. Run `make browser-test` with port 8080 free. For Playwright Chromium, omit the channel and first run `npm ci` and `npx playwright install chromium` inside `.github/browser`. CI runs the test in the existing build job and sets `RADYARD_TEST_PREFLIGHT` to the real preflight executable. The local test uses the preflight binary beside the server and provides temporary data and a stub Radiance server. This affects only the test process.

The Playground supports one user message per request, without streaming. Both gateway and browser permissions are checked. Restarting the server clears usage counters. Keys and revocations are kept.
