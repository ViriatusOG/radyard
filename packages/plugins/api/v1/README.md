# `radyard.plugins.api.v1`

Version 1 public contract for trusted plugin sources, native installation, compatibility, and activation.
The contract version is independent of application releases and SQLite migration numbers.

## Security and source model

`Principal` is supplied by the authenticated composition root. Adding, trusting, installing, and activating
require `admin == true`; a UI role alone does not grant permission. `PluginSource` supports `Git` and
`Forgejo` repositories. `radiance_ktq_source()` supplies the pinned canonical Forgejo coordinates for
`radiance-ktq` (`ktq-2.14.0-r0.7.16`) but starts untrusted. An administrator must explicitly trust it before
installation.

## Artifact selection

`select_artifact(release, target)` prefers a release tarball only when every requested GPU target and the
ROCm and glibc versions match exactly. Missing metadata does not make a tarball eligible. Otherwise it
selects the source archive for a native build against the installed Radiance SDK. `ArtifactPayload` carries
the host-computed SHA-256 digest; installation rejects a missing payload, malformed digest, or mismatch
before calling `NativePluginHost`.

## Installation and activation

`InstallPlan` contains a versioned `install_dir` beneath the external `PluginPaths.install_root`. Cache,
installation, and database paths must be absolute, must not contain `.` or `..` segments, and must be outside
`EngineIdentity.install_dir`. `NativePluginHost` must return at least one `.so` beneath that versioned
installation directory and report checksum verification. Installed Radiance prefixes are never write targets.

`RadInfoPlugins.inspect` is the injected equivalent of `rad-info --plugins --home HOME`. The runtime builds a
candidate `RADIANCE_HOME` by prepending the plugin home to the engine's existing home. It requires matching
engine and plugin Radiance version/ABI metadata and no reported failures before calling
`NativePluginHost.activate`. A false compatibility result is returned with reasons and does not change the
active installation.

## Main service signatures

```text
PluginService.add_source(Principal, PluginSource) -> PluginSource fails { PluginError }
PluginService.trust_source(Principal, str) -> PluginSource fails { PluginError }
PluginService.list_sources() -> Vec<PluginSource>
PluginService.plan_install(InstallRequest) -> InstallPlan fails { PluginError }
PluginService.install(Principal, InstallRequest) -> PluginInstallation fails { PluginError }
PluginService.list_installations() -> Vec<PluginInstallation>
PluginService.active_installation() -> Option<PluginInstallation>
PluginService.check_compatibility(u64, ActivationRequest) -> PluginCompatibility fails { PluginError }
PluginService.activate(Principal, u64, ActivationRequest) -> ActivationResult fails { PluginError }
PluginService.status() -> OperationStatus
PluginService.persistence() -> PersistenceStatus
PluginService.durable_status() -> OperationStatus
PluginService.migrate() fails { PluginError }
```

The narrow injected boundaries are `NativePluginHost.install/activate` and `RadInfoPlugins.inspect`.
