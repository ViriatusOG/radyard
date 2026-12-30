# Radyard

Radyard is a self-hosted web frontend for the Radiance AMD GPU inference server. This repository contains an integrated pre-release checkpoint on `next`; it is not a production release or an approved production deployment.

## Approved direction

- Backend and tooling: Blood, with server-rendered HTML, native forms and embedded CSS as the default web approach. Blood `ui.web` remains optional.
- Engine baseline researched: Radiance 2.14.0 / plugin ABI 54 and radiance-ktq `ktq-2.14.0-r0.7.16`.
- Preferred host baseline, subject to hardware validation: Ubuntu 24.04.5 LTS + HWE 7.0 + exact ROCm 10.1.0.
- GitHub repository: `https://github.com/ViriatusOG/radyard`.

## Documentation

- [Build brief](docs/BRIEF.md)
- [Research and release-gate findings](docs/FINDINGS.md)
- [Architecture](docs/ARCHITECTURE.md)
- [Approved UI design](docs/DESIGN.md)
- [UI mockup comparison](docs/mockups/README.md)
- [Dependencies](docs/DEPENDENCIES.md)
- [Installation and production gates](docs/INSTALL.md)
- [Project state](docs/STATE.md)

## Quick install

Run [`install.sh`](install.sh) for a user-local installation of the preflight, server, and `radctl` binaries. The script does not require sudo, Docker, Node, or npm. See [Installation](docs/INSTALL.md) for options and runtime setup.

## Branch and release rules

All phase work, commits, and pushes belong on `next`. `main` is production-ready only and is never pushed or force-pushed directly. Promotion requires a passing `make verify` and user approval. Production releases use Semantic Versioning tags on `main`; `next` test builds use pre-release identifiers.

## What works on next

Use a private, persistent directory for `RADYARD_DATA_DIR`. The first administrator, local users, roles and scoped permissions survive restarts in `accounts.json`. Sessions, audit entries, throttling counters, gateway keys and usage stay in memory.

1. Set `RADIANCE_URL` to your local Radiance server (default `http://127.0.0.1:8000`). Start Radyard using the installer’s printed commands.
2. Open the loopback workspace on port 8080 and complete first-run setup. Overview requests health and fleet data. Load and unload use a single Radiance model ID.
3. In **Settings → API keys & usage**, create a key limited to the model you want to use. Copy it once and note the revocation ID.
4. Open **Playground**, enter that key and model, and send a message. The server accepts single-turn, non-streaming chat and forwards the message to Radiance. A standalone client-facing OpenAI API is still pending.

## Workspace

- **Overview** shows GPU memory and model activity. Enable the refresh control to poll every five seconds. Accounts with metrics permission can inspect reported context, KV cache, expert tiers and request slots. A slot is a scheduler position. Multiple requests can belong to one person.
- **Models** searches public Hugging Face repositories. The optional host worker queues pinned RAD and GGUF files, verifies size and SHA-256 and adds verified files to the library. Set `HF_HUB_OFFLINE=1` to disable Hub access.
- **Models → Presets** saves versions to `presets.json` under `RADYARD_DATA_DIR`. Choose GPUs by PCI address, split one model or make independent TP1 copies. Reserve starts at 256 MiB per GPU and accepts 96 MiB. Memory estimates require measured inputs for the model. Extra flags accept `tp-wire`, `max-num-batched-tokens` and `prefix-cache-mib`, one key=value per line.
- **Models → Benchmarks** measures the served model through a scoped gateway key. Admins can select multiple saved presets on a dedicated managed fleet. The final activated configuration stays active. Label the active configuration, choose warm-up, batch count and parallel requests, then confirm. Results compare browser-observed end-to-end latency and aggregate output tokens per second when usage is reported. Enable the concurrency comparison to run powers of two up to the chosen maximum, including the exact maximum. Save results as JSON before leaving the page. The export omits the prompt and key. Advanced BetterBench jobs need host adapters.
- **Settings → Users, roles & workspaces** lets administrators create and disable accounts, assign roles, manage grants, end sessions and review recent events. Grants add to role permissions. For access to one model, start with Viewer and grant UseModels for the exact model.
- **Settings → Harnesses** runs isolated microPi and DeepSeek tasks on a configured Linux host. Assign an existing directory under the private workspace parent in **Settings → Users**. See [Linux host integration](docs/HOST.md) for setup, dependencies and isolation limits.

Use `RADYARD_PORT` to override 8080. Use separate data directories for separate web servers. For a remote engine or reordered GPU visibility, specify lowercase PCI addresses in Radiance card order, for example `RADYARD_GPU_PCI=0000:01:00.0,0000:03:00.0`. Otherwise Radyard uses local DRM numbers. Review the mapping on Overview. Preset preview resolves numeric IDs only when every selected GPU is available. Saved YAML retains PCI addresses and requires engine-side translation and validation.

Admins can choose **Check with Radiance** for a dry run. With a managed host the engine sees the existing server settings plus the proposed models. **Review and activate** replaces the entire marked fleet block on a dedicated instance. See [Linux host integration](docs/HOST.md) before enabling this option.

## Engine logs

Open **Settings → Engine logs**. Admins can grant global `ViewEngineLogs` in user settings. This exposes captured output across all models and users. Only admins can change the capture threshold and retention.

The HTTP connection to Radiance does not include its process output. On the server, use one collector under the same account and private absolute data directory as the web server. Adjust the unit name and binary path for your installation.

```sh
umask 077
export RADYARD_DATA_DIR=/absolute/path/to/radyard-data
journalctl -u radiance.service -f -n 0 -o cat | RADYARD_CAPTURE_LOGS=1 radyard-server
```

Alternatively pipe the engine’s combined stdout and stderr into the same collector. Leave it running for continuous capture. Times are UTC at ingestion. The collector drops debug lines and uses keyword matching for severity, component and sensitive fields. Avoid enabling request body logging. Review excerpts before sharing because unmarked sensitive data can remain. Only the saved preset summary is included when selected, without extra flags.

The collector stores JSON lines in `engine-logs/`. Rotation occurs at 256 KiB or one hour of incoming output. The size budget counts each segment as 256 KiB. Expired segments disappear from reads and are removed on rotation or policy save. Retention leaves source logs unchanged. Live view polls the latest segment every four seconds. Load older segments to extend a search. Selecting lines pauses updates.

## Verification and limits

On macOS arm64, Blood 0.0.26 passed `make verify` with 191 tests, including account recovery and model controls. The installer builds all three binaries. A headless Chrome test covers setup, login after restart, navigation, model commands, key scope and revocation, chat, search failure and logout with a loopback Radiance test server. The installed preflight permits the frontend on Apple Silicon with an explicit warning. Local AMD inference requires Linux. See [installation and test instructions](docs/INSTALL.md).

Release work includes broader hardware testing, Linux packaging, gated and multi-file downloads, persistent domain storage, external gateway routes and streaming, plugin installation, updates, automated benchmark scheduling, isolated harness execution and complete restore workflows. SQLite restore remains opt-in. See [project state](docs/STATE.md) before deployment.
