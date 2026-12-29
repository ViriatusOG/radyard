# `radyard.harness.api.v1`

Version 1 public contract for harness adapters, installations, profiles, plugins, configuration,
and restore participation. The contract version is independent of application and adapter releases.

## Contract surface

`HarnessService` exposes adapter registration/listing, detect/install/configure/start/stop/health/
version/releases/update/plugin operations, data recording, snapshots, and scoped restore. Every
mutation accepts an authenticated `Principal`; install, configure, adapter, plugin, snapshot, and
restore mutations require `admin`, while start/stop/health/version/data use requires either admin
or the separate `can_use_harness` permission.

`AdapterManifest` declares all adapter operations and the safety metadata used to generate UI:
schema/adapter versions, repository and distribution, pinned runtime, disabled self-update,
plugin kind, profile support, localhost-only interface, and unprivileged systemd sandbox flags.
`deepseek_harness_manifest()` and `micro_pi_manifest()` are independent metadata definitions. They
do not import, vendor, or patch either upstream program and do not claim a live adapter.

`HarnessCli`, `HarnessNetwork`, `HarnessConfigStore`, and `HarnessFileSystem` are injected effects.
The runtime also uses `std.sys.Clock` and the public gateway `ApiKeyService`/`GatewayService` APIs.
Tests provide deterministic layers; live implementations are composition-root concerns.

`generate_config()` turns discovered loaded models into deterministic adapter-neutral configuration.
It retains model scope, streaming/tool-call/developer-role capabilities, and explicit warnings when
a capability is not declared. Each installation receives its own gateway key with `allow_all_models`
false and only the selected models.

`HarnessSnapshot` and `HarnessRestoreResult` model installed versions, runtimes, plugins, profiles,
lockfiles, configs, sessions, and user data. Scoped restore changes only the requested harness;
newer data is preserved and incompatible data is copied with warnings. The runtime also implements
`radyard.restore.api.v1.SnapshotParticipant` for registry composition.

`OperationStatus`, `PersistenceStatus`, and `live_status()`/`durable_status()` make simulated,
unsupported, volatile, and durable states explicit. A fake never silently becomes a live or durable
adapter.
