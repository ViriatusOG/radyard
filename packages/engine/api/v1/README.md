# `radyard.engine.api.v1`

Version 1 public contract for Radyard's engine boundary. It has two narrow effects and one
domain service:

- `RadianceTransport.send(RadianceRequest) -> RadianceResponse fails { EngineError }` carries
  HTTP-shaped requests, caller headers, socket peer metadata, query, and body.
- `PciInventory.cards() -> Vec<GpuCard> fails { EngineError }` supplies stable PCI identities.
- `EngineService` exposes `status`, `persistence`, `build_status`, `systemd_status`, `migrate`,
  `build`, `service_control`, `fleet`, `health`, `metrics`, `stats`, `reload`, `reload_check`,
  `control_model`, and `inventory`.

`control_model(caller, name, action, wait)` accepts `Load`, `Unload`, `Park`, `Pin`, or `Unpin`.
Load uses Radiance's `?wait=0` when `wait` is false. Unload retains Radiance's drain/conflict
behavior; no unsupported force flag is invented.

The runtime reports `Ready` for the transport adapter, `Simulated` for the fake bundle, and
`Unsupported`/`Unimplemented` for persistence, builds, and systemd. These statuses are part of
the contract: a host operation is never silently reported as successful.

The implementation uses the source-derived routes `/admin/fleet`, `/admin/reload`,
`/admin/reload/check`, `/health`, `/metrics`, `/stats`, and `/admin/models/:name/:action`.
API-key and keyless `local_operator` behavior is tested by the fake transport. Radiance numeric
card IDs are translated through `PciInventory`; a missing mapping returns `PciMapping` rather
than inventing a stable identity.
