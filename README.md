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
3. In **Connect an app**, create a key limited to the model you want to use. Copy it once and note the revocation ID.
4. Open **Playground**, enter that key and model, and send a message. The server accepts single-turn, non-streaming chat and forwards the message to Radiance. A standalone client-facing OpenAI API is still pending.

## Verification and limits

On macOS arm64, Blood 0.0.26 passed `make verify` with 187 tests, including account recovery and model controls. The installer builds all three binaries. A headless Chrome test covers setup, login after restart, navigation, model commands, key scope and revocation, chat, search failure and logout with a loopback Radiance test server. The installed preflight permits the frontend on Apple Silicon with an explicit warning. Local AMD inference requires Linux. See [installation and test instructions](docs/INSTALL.md).

Release work includes validating a real AMD host, Linux packaging, live model downloads and preset application, persistent domain storage, external gateway routes and streaming, plugin installation, updates, benchmarks, harnesses and complete restore workflows. SQLite restore remains opt-in. See [project state](docs/STATE.md) before deployment.
