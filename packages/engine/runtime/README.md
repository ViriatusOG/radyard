# `radyard.engine`

The runtime is a typed adapter over `RadianceTransport` and `PciInventory`. It decodes the
inspected Radiance wire fields, preserves optional telemetry as `None`, and attaches PCI
addresses to fleet cards and model placements.

Current host boundaries are explicit:

- SQLite persistence: `Unsupported`; `migrate()` fails with `EngineError.Unsupported`.
- Radiance builds: `Unimplemented`; `build()` fails with `EngineError.Unsupported`.
- systemd service control: `Unimplemented`; `service_control()` fails with
  `EngineError.Unsupported` (an empty operation is `InvalidRequest`).

The SQL file is only a schema placeholder and is not an applied migration. No live HTTP socket,
systemd, build, or GPU integration is claimed by the offline tests.
