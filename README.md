# Radyard

Radyard is a self-hosted web frontend for the Radiance AMD GPU inference server. This repository contains an integrated pre-release checkpoint on `next`; it is not a production release or an approved production deployment.

## Screenshots

These screenshots show the Radyard interface with simulated Radiance telemetry and a demo account.

![Radyard Overview with one table of models and one table of GPUs](docs/screenshots/overview.png)

<details>
<summary>Model page, model search, preset editor, and engine logs</summary>

### Model page

![Model page with running requests, output speed, and where the model is stored](docs/screenshots/model-page.png)

### Model search

![Hugging Face search listing repositories with files Radiance can load](docs/screenshots/discover.png)

### Preset editor

![Preset editor with GPU selection and a memory estimate for each GPU](docs/screenshots/preset-editor.png)

### Engine logs

![Engine logs with search, error and warning filters, and copy controls](docs/screenshots/engine-logs.png)

</details>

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
- [Feature audit](docs/FEATURE-AUDIT.md)

## Install on a server

On Ubuntu 24.04 or newer, this installs Radyard with everything it needs and starts it at every boot:

```sh
curl -fsSL https://raw.githubusercontent.com/ViriatusOG/radyard/next/setup.sh | sudo bash
```

It uses what the server already has, adds only what is missing, and never installs or changes ROCm. Run it again to update. To remove what it added, run `sudo radyard uninstall`. Your data stays unless you add `--delete-data`. See [Install on a server](docs/INSTALL.md#install-on-a-server).

## Build only the programs

Run [`install.sh`](install.sh) for a user-local installation of the preflight, server, and `radctl` binaries. The script does not require sudo, Docker, Node, or npm. See [Installation](docs/INSTALL.md) for options and runtime setup.

## Branch and release rules

All phase work, commits, and pushes belong on `next`. `main` is production-ready only and is never pushed or force-pushed directly. Promotion requires a passing `make verify` and user approval. Production releases use Semantic Versioning tags on `main`; `next` test builds use pre-release identifiers.

## What works on next

Use a private, persistent directory for `RADYARD_DATA_DIR`. Accounts, role grants, saved presets and gateway key hashes survive restarts. Web sessions and gateway usage counters stay in memory.

1. Set `RADIANCE_URL` to your Radiance server. The default is `http://127.0.0.1:8000`. Start Radyard using the installer’s printed commands.
2. Open the loopback workspace on port 8080. Setup asks for the code that Radyard printed in its terminal or service log, so only someone who runs the server can create the administrator.
3. Choose a configured model in **Overview**, or use **Load a saved preset** to review and apply a managed configuration on a host with the optional integration.
4. Open **Playground**, choose the model, and send a message. Your signed-in account can use its allowed models. An API key is optional for chat and required for **Benchmarks**. The Playground supports single-turn, non-streaming chat.

## Workspace

- **Overview** updates automatically while visible and shows VRAM, utilization, temperature and model activity. Pause updates under **Diagnostics**. Use **Model monitor** and **Live sessions** for KV usage, context, expert tiers and request slots when Radiance reports them. A slot represents an engine request.
- **Models** searches public Hugging Face repositories. The optional host worker queues pinned RAD and GGUF files, verifies size and SHA-256 and adds verified files to the library. Cancel a download or delete a file there. A file that a preset or Radiance uses is kept. Set `HF_HUB_OFFLINE=1` to disable Hub access.
- **Models → Presets** saves versions to `presets.json` under `RADYARD_DATA_DIR`. Choose GPUs by PCI address, split one model or make independent TP1 copies. Duplicate or delete a preset next to the picker. Reserve starts at 256 MiB per GPU and accepts 96 MiB. Memory estimates require measured inputs for the model. Extra flags accept `tp-wire`, `max-num-batched-tokens` and `prefix-cache-mib`, one key=value per line.
- **Models → Benchmarks** measures the served model through a scoped gateway key. Admins can select multiple saved presets on a dedicated managed fleet. The final activated configuration stays active. Label the active configuration, choose warm-up, batch count and parallel requests, then confirm. Radyard sends the parallel requests itself, up to 16 at once. Results compare end-to-end latency measured on the Radyard server and aggregate output tokens per second when usage is reported. Enable the concurrency comparison to run powers of two up to the chosen maximum, including the exact maximum. Save results as JSON before leaving the page. The export omits the prompt and key. Advanced BetterBench jobs need host adapters.
- **Settings → Users, roles & workspaces** lets administrators create, disable and delete accounts, set a new password, assign roles, manage grants, end sessions and review recent events. Everyone can change their own password in the account menu. If nobody can sign in, [reset a password on the server](docs/INSTALL.md#locked-out).
- **Settings → Backup** downloads accounts, presets and API keys as one file. See [Backup](docs/INSTALL.md#6-backup) to put it back.
- **Permissions**: Grants add to role permissions. For access to one model, start with Viewer and allow using that model. The permission to edit presets can also be limited to the preset of one model.
- **Settings → Harnesses** runs isolated microPi and DeepSeek tasks on a configured Linux host. Assign an existing directory under the private workspace parent in **Settings → Users**. See [Linux host integration](docs/HOST.md) for setup, dependencies and isolation limits.

## Connect another app

Create a key in **Settings → API keys**, limit it to the models the app needs, choose a last day and usage limits if you want them, and give the app the key and Radyard's address followed by `/v1`. Radyard serves `GET /v1/models` and `POST /v1/chat/completions`, `/v1/completions`, `/v1/messages`, `/v1/embeddings` and `/v1/rerank`, with streamed replies. A key can never do more than the account that created it: disabling that account or removing its model access stops the key as well.

Radyard listens only on its own machine. See [Other apps](docs/INSTALL.md#other-apps) to reach it from another one.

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

Release work includes broader hardware testing, Linux packaging, gated and multi-file downloads, persistent domain storage, plugin installation, updates, automated benchmark scheduling, isolated harness execution and complete restore workflows. SQLite restore remains opt-in. See [project state](docs/STATE.md) before deployment.
