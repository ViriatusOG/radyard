# `radyard.presets`

The presets runtime implements `radyard.presets.api.v1.PresetService` with a mutex-protected,
volatile in-memory state machine. It supports typed create/get/list/update, explicit hand edits,
clone, history, compare, versioned import/export, YAML generation, validation, and apply decisions.

The runtime requires an injected `RadiancePresetAdapter`; it does not open a socket, run a GPU, or
claim a live Radiance check. `RuntimeWithoutEngine` is provided for early composition and tests and
returns explicit `Unsupported` validation/apply results. `migrate()` returns
`PersistenceUnsupported`, and `persistence()` returns `Volatile`.

The SQL file under `migrations/` is the owned schema for a future durable adapter. It is not applied
by this runtime and must not be described as durable persistence until a database adapter and
migration runner are composed.

Behavior and contract tests use deterministic fakes and require no GPU or internet.
