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

## Quick install

Run [`install.sh`](install.sh) for a user-local installation of the preflight, server, and `radctl` binaries. The script does not require sudo, Docker, Node, or npm. See [Installation](docs/INSTALL.md) for options and runtime setup.

## Branch and release rules

All phase work, commits, and pushes belong on `next`. `main` is production-ready only and is never pushed or force-pushed directly. Promotion requires a passing `make verify` and user approval. Production releases use Semantic Versioning tags on `main`; `next` test builds use pre-release identifiers.

## Current verification

The Phase 0 research and Phase 1 through Phase 8 checkpoints are historical milestones; the current checkpoint is the native SQLite restore and user installer on `next`. Real-lockfile verification with Blood 0.0.26 passed the architecture check, `blood check`, and the full offline `make verify` gate with 182/182 tests (153 executed, 29 cached). Preflight, server, and `radctl` binaries build, and feasible loopback smoke checks do not constitute browser E2E, hardware validation, portable packaging, or production approval. The Blood spike branch is published on [ViriatusOG/radyard-sqlite-restore](https://github.com/ViriatusOG/radyard-sqlite-restore), and hosted CI execution remains pending. The user installer was also run into a temporary prefix, with installed `radctl` and server smoke checks passing. Restore snapshots, portable backup export/inspection/checksum-verified import (including `radctl backup` commands), model downloads/library operations, typed preset YAML/history/validation boundaries, gateway API keys/proxy/quota/usage contracts, trusted plugin installation/activation, health-gated update workflows, BetterBench runs/history/comparisons, harness adapter lifecycle contracts, and the permission-aware playground are covered by deterministic and native tests.

The restore package includes opt-in `DurableRuntime`, filesystem journal/artifact adapters, and a native SQLite backup/restore adapter. Default app roots remain volatile. `RADYARD_RESTORE_DURABLE=1` selects durable journal composition through the public pre-initialization `RestoreInitializer`; `RADYARD_RESTORE_SQLITE=1` additionally selects a dedicated file-backed SQL pool. The saved standalone image path is configured independently with `RADYARD_RESTORE_SAVED_IMAGE`, and identical live/saved paths are rejected so capture cannot overwrite the live database. Native restore uses connection-replacing `restore_bytes` and `integrity_check`; configured WAL readers return `BackupError.Busy`, while in-memory and older SQLite layers retain explicit unsupported behavior. The real lockfile and adapter source pin Blood commit `503fdf0a4da293164a253af5737c35bdd399e58b`, published on the `ViriatusOG/radyard-sqlite-restore` fork. Participant and health-gate adapters, other live Hugging Face, gateway transport/hash, plugin native/rad-info, update release/artifact/platform/restore/health adapters, BetterBench subprocess, harness CLI/network/systemd, and the default live server's restore/backup host adapters remain unsupported or unimplemented. No real GPU, browser E2E, external live adapter, power-loss, portable packaging, or production release pass is claimed. See [Installation](docs/INSTALL.md) for the supported baseline, build/run commands, backup workflow, and exact remaining production gates.
