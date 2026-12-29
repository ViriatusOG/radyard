# `radyard.app.api.v1`

Version 1 public application façade. The web layer depends on this contract rather than domain runtimes
or tables. It contains the existing domain status probes plus web-facing authentication DTOs, permission
checks, and presentation-neutral view models.

The server composition root adapts `radyard.auth.api.v1`, `radyard.engine.api.v1`, and
`radyard.monitor.api.v1` services to these DTOs. Web code does not import domain packages directly.
Dashboard status is the combined engine/monitor implementation status: any simulated implementation
makes the dashboard `Simulated`, and any unimplemented implementation makes it `Unimplemented`.
Dashboard rows report engine health, fleet/model/card data, and monitor inventory/metrics; failed or
unavailable reads are shown explicitly rather than converted into healthy values.

Models, presets, updates, restore, and gateway views remain `Unimplemented` until their corresponding
modules are composed. No placeholder runtime value is presented as live data.
