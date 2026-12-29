# `radyard.updates`

Volatile update domain runtime with private in-memory channel, candidate, and run state. The state is internal to this package; `runtime/migrations/0001_init.sql` defines the future durable schema but is not applied by the current runtime.

## Flow

An approved candidate executes download → verify → snapshot → apply → health checks → commit. A failure after apply invokes platform and restore rollback and publishes `RolledBack`; a rollback failure is reported as `Failed` with `RollbackFailed`. Verification failures and compatibility failures happen before apply.

Health checks cover the app watchdog, engine startup, `/health`, plugin loading, and one short request for every pinned model. Engine and plugin candidates are checked as one compatible set before snapshot/apply. Engine candidates include matching plugin releases or remain blocked with a reason. Engine installs use `/var/lib/radyard/engine/<version>`; app and plugin installs likewise use versioned prefixes.

Manual checks and optional schedule-driven checks use the injected `std.sys.Clock`. No background scheduler is started by this package.

## Explicit limitations

- Release, artifact, platform, restore, health, and pinned-model effects must be supplied by the composition root or a fake.
- Persistence is volatile; durable journal recovery and migration are unsupported.
- Live Git/Forgejo/GitHub transport, artifact signature verification, systemd watchdog, Radiance startup, native plugin loading, model requests, and restore integration remain adapter responsibilities.
- A failed live rollback must be surfaced; this runtime does not claim that an incompatible set was successfully restored when the injected rollback fails.
