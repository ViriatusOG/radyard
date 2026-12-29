# `radyard.harness.fake`

Deterministic in-memory host for contract and behavior tests. `Fake` composes the real volatile
runtime with fake CLI, network, config, filesystem, gateway, status, and test-clock layers. Each
`provide` gets fresh state and no real capabilities.

The control services expose recorded requests/writes/copies/discards/symlinks and allow deterministic
release, model, health-response, and failure injection. `FakeGateway` implements the public gateway
API surfaces used by the runtime and records model-scoped keys and proxy requests. A fake adapter can
be registered through `HarnessService.register_adapter` without rebuilding the app.

The fake is simulated and volatile; it does not claim live upstream support or durable persistence.
