# `radyard.presets.api.v1`

Version 1 public contract for named, per-model typed presets. The API contains DTOs, pure
validation/YAML/diff helpers, the `PresetService` contract, and the narrow injected
`RadiancePresetAdapter` boundary. It has no host capabilities.

## Typed data

`PresetSettings` covers `context_length`, `tensor_parallel_width`, stable-PCI `cards`,
`SamplingDefaults` (temperature, top-p, top-k, min-p, max tokens), `DrafterSettings`,
`ParkingSettings`, `vram_headroom_bytes`, and typed `PluginOption` values. `Preset`,
`PresetVersion`, `PresetImport`, `PresetExport`, `PresetDiff`, `ValidationReport`,
`ApplyResult`, and `PresetSchema` are the public transfer types.

`PresetSettings.default()` deliberately has an empty card list. No GPU count, order, or PCI
identity is invented; callers must select stable PCI addresses and set a matching TP width before
calling `create_preset`.

## Pure helpers

```blood
PresetSettings.default() -> PresetSettings
validate_settings(settings: PresetSettings) -> Result<(), PresetError>
generate_preset_yaml(model: str, name: str, settings: PresetSettings) -> str
diff_preset_yaml(before: str, after: str) -> PresetDiff
yaml_quote(value: str) -> str
preset_schema() -> PresetSchema
```

The generator emits a deterministic Radiance-shaped candidate using `memory.gpu-headroom-mib`,
`models`, `tp`, `cards`, `max-model-len`, `temp`, `top-p`, `top-k`, `min-p`,
`num-speculative-tokens`, `draft-window`, `draft-coupling`, `preload`, `pin`, `park`, `ttl`, and
`plugin-options`. The diff helper provides a readable unified display without requiring a host
diff package. These are candidate representations, not proof of live Radiance acceptance.

## Service contract

```blood
pub service PresetService {
    fn status() -> OperationStatus
    fn persistence() -> PersistenceStatus
    fn migrate() fails { PresetError }
    fn create_preset(model: str, name: str, settings: PresetSettings) -> Preset fails { PresetError }
    fn get_preset(model: str, name: str) -> Preset fails { PresetError }
    fn list_presets(model: str) -> Vec<Preset>
    fn update_preset(model: str, name: str, expected_version: u64, expected_raw_yaml: str, settings: PresetSettings) -> Preset fails { PresetError }
    fn hand_edit_preset(model: str, name: str, expected_version: u64, raw_yaml: str, settings: PresetSettings) -> Preset fails { PresetError }
    fn clone_preset(source_model: str, source_name: str, target_model: str, target_name: str) -> Preset fails { PresetError }
    fn history_preset(model: str, name: str) -> Vec<PresetVersion> fails { PresetError }
    fn compare_presets(source_model: str, source_name: str, target_model: str, target_name: str) -> PresetDiff fails { PresetError }
    fn import_preset(import: PresetImport) -> Preset fails { PresetError }
    fn export_preset(model: str, name: str) -> PresetExport fails { PresetError }
    fn validate_yaml(candidate_yaml: str) -> ValidationReport fails { PresetError }
    fn apply_preset(model: str, name: str, expected_version: u64, expected_raw_yaml: str, settings: PresetSettings) -> ApplyResult fails { PresetError }
    fn schema() -> PresetSchema
}
```

`update_preset` and `apply_preset` require both the expected version and the exact raw YAML that
the caller last read. A changed hand-edited document returns `HandEditConflict`; a stale version
returns `VersionConflict`. `hand_edit_preset` is the explicit operation that records a hand edit as
a new version and preserves the previous version in history.

`RadiancePresetAdapter` is injected by the composition root:

```blood
fn check_command(candidate_yaml: str) -> RadianceCheckResult fails { PresetError }
fn check_reload(candidate_yaml: str) -> RadianceCheckResult fails { PresetError }
fn reload(candidate_yaml: str) -> ApplyResult fails { PresetError }
fn restart(candidate_yaml: str) -> ApplyResult fails { PresetError }
```

The runtime combines the two check results and chooses hot reload or restart from the reported
requirements. It never calls Radiance directly and never converts an unavailable adapter into a
successful validation or apply operation.

## Persistence and integration limits

The supplied runtime is volatile and reports `Simulated` plus `Volatile`; `migrate` returns
`PersistenceUnsupported`. `RuntimeWithoutEngine` reports unsupported command/reload/restart
checks. A durable SQL adapter and a live engine adapter must be composed by the application before
claiming `Durable` or `Ready` host integration.

Import accepts a versioned `PresetImport` containing both typed settings and raw YAML. This keeps
raw hand edits lossless without silently guessing how an arbitrary YAML document maps to the typed
schema. Export returns the same versioned representation. Stable PCI card IDs must be translated
to Radiance's numeric card IDs by the live engine adapter before real validation.
