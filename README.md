# Radyard

Radyard is a self-hosted web frontend for the Radiance AMD GPU inference server. This repository is currently in the Phase 1 architecture and workspace-skeleton stage; it is not a production release.

## Approved direction

- Backend and tooling: Blood, with server-rendered HTML + HTMX + embedded JS/CSS as the default web approach. Blood `ui.web` remains optional.
- Engine baseline researched: Radiance 2.14.0 / plugin ABI 54 and radiance-ktq `ktq-2.14.0-r0.7.16`.
- Preferred host baseline, subject to hardware validation: Ubuntu 24.04.5 LTS + HWE 7.0 + exact ROCm 10.1.0.
- GitHub repository: `https://github.com/ViriatusOG/radyard`.

## Documentation

- [Build brief](docs/BRIEF.md)
- [Phase 0 findings](docs/FINDINGS.md)
- [Architecture](docs/ARCHITECTURE.md)
- [Approved UI design](docs/DESIGN.md)
- [UI mockup comparison](docs/mockups/README.md)
- [Dependencies](docs/DEPENDENCIES.md)
- [Installation and production gates](docs/INSTALL.md)
- [Project state](docs/STATE.md)

## Branch and release rules

All phase work, commits, and pushes belong on `next`. `main` is production-ready only and is never pushed or force-pushed directly. Promotion requires a passing `make verify` and user approval. Production releases use Semantic Versioning tags on `main`; `next` test builds use pre-release identifiers.

## Current verification

Phase 0 research and the Phase 1 through Phase 8 checkpoints are implemented. The integrated `make verify` gate passed the architecture check, `blood check`, and 157/157 tests. The preflight, server, and `radctl` binaries build; live smoke returned health 200 with security headers and redirected both the dashboard and `/backups` to first-run setup with 303. Restore snapshots, portable backup export/inspection/checksum-verified import, model downloads/library operations, typed preset YAML/history/validation boundaries, gateway API keys/proxy/quota/usage contracts, trusted plugin installation/activation, health-gated update workflows, BetterBench runs/history/comparisons, harness adapter lifecycle contracts, and the permission-aware playground are covered by deterministic and native tests. Domain runtimes remain explicitly volatile; live Hugging Face, gateway transport/hash, plugin native/rad-info, update release/artifact/platform/restore/health adapters, BetterBench subprocess, harness CLI/network/systemd, durable journal migration, native `restore_image`, and the live server's restore/backup host adapters remain unsupported or unimplemented. `radctl` currently exposes snapshot/restore/rollback/health commands but no backup export/import subcommands. No hardware, browser E2E, power-loss, or production release pass is claimed yet. See [Installation](docs/INSTALL.md) for the supported baseline, build/run commands, backup workflow, and production gates.
