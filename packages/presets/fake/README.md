# `radyard.presets.fake`

`Fake` is a fresh bundle of the volatile presets runtime and a deterministic `FakeRadianceAdapter`.
It requires no GPU, socket, clock, internet, or persistent database.

`FakeRadianceControl` can replace command/reload-check results and reload/restart results, and can
inspect the recorded adapter calls. Tests use it to verify validation propagation, hot-reload versus
restart decisions, blocked/unsupported applies, and hand-edit conflict behavior. `Simulated` and
`Volatile` remain the reported statuses; the fake does not claim live engine validation or durable
persistence.
