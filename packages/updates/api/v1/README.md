# `radyard.updates.api.v1`

Version 1 public contract for independent app, engine, and plugin update channels.

## Domain API

`UpdateService` exposes channel configuration and schedules, manual release checks and scheduled checks, candidates, approval, runs, and the active component set. `UpdateChannel`, `UpdateCandidate`, and `UpdateRun` are typed DTOs; candidate and run statuses are separate so a blocked or rolled-back operation cannot be mistaken for a committed update.

The default app channel points to `https://github.com/ViriatusOG/radyard` but starts unconfigured and disabled. A configured app channel remains disabled until the injected release source returns a tagged release. The default engine source is `https://git.stilldeadco.de/radiance/radiance-ro.git`; the default plugin source is the configured radiance-ktq repository. Every channel requires manual approval and has scheduled checks disabled by default.

## Injected effects

The contract defines narrow boundaries for release metadata (`UpdateReleases`), artifact download/verification (`UpdateArtifacts`), platform apply/rollback and compatibility (`UpdatePlatform`), snapshots (`UpdateRestore`), health gates (`UpdateHealth`), and pinned model selection (`UpdatePinnedModels`). These are composition-root adapters, not hidden network, GPU, or durable-storage calls.

App artifacts require both checksum and signature verification. Plugin artifacts require checksum verification. Engine candidates carry matching plugin releases and use versioned install prefixes. Plugin candidates for a different installed engine ABI/version are returned as blocked candidates with a reason. Engine history discontinuity is exposed as a warning.

## Persistence and adapter status

The runtime is volatile and reports `PersistenceStatus.Volatile`; `live_status()` and durable migration are explicitly `Unimplemented`, and migration returns `PersistenceUnsupported`. No live network, systemd, GPU, SQLite, signature-key, or restore adapter is claimed by this package alone.
