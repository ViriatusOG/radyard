# `radyard.core.api.v1`

Version 1 public contract for the core module. The package contains public DTOs and service
interfaces only; implementation state lives in `radyard.core.internal` and is not part of this API.

The services are `CoreApi`, `Config`, `Logger`, `EventBus`, and `JobQueue`. `CoreApi` retains the
original status probe and adds `durable_status` plus `migrate` so an unavailable durable host
operation is reported explicitly as `CoreError.Unsupported` rather than silently succeeding.

Configuration values are typed as `ConfigValue.Text`, `ConfigValue.Number`, or
`ConfigValue.Boolean`. Log records carry a `LogLevel` and owned message. Event envelopes carry
schema version 1, a topic, a typed `EventPayload`, event/trace/causation IDs, an aggregate ID, and
a per-aggregate sequence number. `EventBus.publish` is idempotent by `event_id`; `drain` removes
only pending events for the requested topic while `events` retains the full in-memory history.

Jobs have explicit `Queued`, `Running`, `Succeeded`, `Failed`, and `Cancelled` states. Callers claim
a job, execute the module-owned handler, and report the outcome through `complete`, `fail_job`, or
`cancel`. The API version is independent of migration numbers and application release versions.
