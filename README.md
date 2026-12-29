# Radyard

Radyard is a self-hosted web frontend for the Radiance AMD GPU inference server. This repository contains an integrated pre-release checkpoint on `next`; it is not a production release or an approved production deployment.

## Approved direction

- Backend and tooling: Blood, with server-rendered HTML + HTMX + embedded JS/CSS as the default web approach. Blood `ui.web` remains optional.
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

## Branch and release rules

All phase work, commits, and pushes belong on `next`. `main` is production-ready only and is never pushed or force-pushed directly. Promotion requires a passing `make verify` and user approval. Production releases use Semantic Versioning tags on `main`; `next` test builds use pre-release identifiers.

## Current verification

The Phase 0 research and Phase 1 through Phase 8 checkpoints are historical milestones; the current checkpoint is the release-gate integration on `next`. The integrated offline `make verify` gate passed the architecture check, `blood check`, and 169/169 tests (167 executed, 2 cached). The preflight, server, and `radctl` binaries build, and feasible loopback smoke checks do not constitute browser E2E, hardware validation, portable packaging, or production approval. Restore snapshots, portable backup export/inspection/checksum-verified import (including `radctl backup` commands), model downloads/library operations, typed preset YAML/history/validation boundaries, gateway API keys/proxy/quota/usage contracts, trusted plugin installation/activation, health-gated update workflows, BetterBench runs/history/comparisons, harness adapter lifecycle contracts, and the permission-aware playground are covered by deterministic and native tests.

The restore package now includes opt-in `DurableRuntime`, filesystem journal/artifact adapters, and a native SQLite online-backup adapter. The app composition roots deliberately retain the volatile runtime: Blood 0.0.26 does not allow these apps to name the internal `RestoreJournal` package, and `DurableRuntime` loads state during layer initialization before an app can call `migrate()`. The fresh-data-directory test in `radctl` records the deliberate `PersistenceUnsupported` failure mode instead of hiding that boundary. Native `SqliteOnlineBackup.restore_image` remains explicitly unsupported. Live Hugging Face, gateway transport/hash, plugin native/rad-info, update release/artifact/platform/restore/health adapters, BetterBench subprocess, harness CLI/network/systemd, and the live server's restore/backup host adapters remain unsupported or unimplemented. No real GPU, browser E2E, external live adapter, power-loss, portable packaging, or production release pass is claimed. See [Installation](docs/INSTALL.md) for the supported baseline, build/run commands, backup workflow, and exact remaining production gates.
