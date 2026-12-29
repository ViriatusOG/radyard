# `radyard.app.api.v1`

Version 1 public application façade. The web layer depends on this contract rather than domain runtimes
or tables. It contains the existing domain status probes plus web-facing authentication DTOs, permission
checks, and presentation-neutral view models.

The server composition root adapts `radyard.auth.api.v1`, `radyard.engine.api.v1`,
`radyard.monitor.api.v1`, and `radyard.restore.api.v1` services to these DTOs. Web code does not import
domain packages directly.
Dashboard status is the combined engine/monitor implementation status: any simulated implementation
makes the dashboard `Simulated`, and any unimplemented implementation makes it `Unimplemented`.
Dashboard rows report engine health, fleet/model/card data, and monitor inventory/metrics; failed or
unavailable reads are shown explicitly rather than converted into healthy values.

Models and presets retain their existing DTO boundaries. Phase 6 adds web-facing gateway, plugin, and
update DTOs in `gateway_api.blood`, `plugin_api.blood`, and `update_api.blood`; the web package still has
no direct domain dependency. The façade exposes key/proxy/usage operations, trusted plugin source and
native installation/activation operations, and update channel/candidate/run operations. Operation,
persistence, and durable statuses remain separate so simulated or volatile data is never presented as
live durable state.

Restore exposes snapshot IDs, status, last-known-good, database size, and explicit operation, persistence,
and durable statuses. Create, restore, and rollback mutations use typed façade errors. Gateway, plugin,
and update mutations likewise use typed errors, and plugin principals are resolved by the server from the
authenticated session rather than trusted from a browser-supplied role.

Phase 8 adds a single-turn playground façade in `playground_api.blood`. `PlaygroundChatRequest` carries the
server-resolved session token, gateway key, request ID, model, prompt, and streaming flag. The server checks
`UseModels` for the selected model and verifies API-key ownership before calling the existing gateway proxy;
`playground_next`, `playground_finish`, and `playground_cancel` retain pull-based streaming and cancellation
contracts. Playground responses preserve the raw upstream body/chunks, and the web-facing view explicitly
labels simulated operation, volatile persistence, unsupported browser SSE, and absent durable history.

Phase 8 also adds portable backup DTOs in `backup_api.blood`. The app façade exposes export, inspect, and
import use cases with web-facing `BackupError`, presentation-safe metadata, archive bytes, checksums, and
import results. The server translates the restore domain's `BackupService` results; web never imports the
restore API directly. Backup views keep operation, persistence, durable, and unsupported host-adapter states
separate, and import is documented as snapshot registration rather than an already-completed restore.
