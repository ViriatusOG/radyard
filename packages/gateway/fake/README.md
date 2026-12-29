# `radyard.gateway.fake`

Deterministic in-memory composition for contract and behavior tests. `Fake` combines the real volatile
runtime with a simulated status, deterministic hash/random/clock effects, and a controllable transport.

`FakeGatewayControl` sets buffered responses, queued streaming chunks, and transport failures, and
exposes upstream requests and cancellation IDs. Each `provide { Fake }` block has isolated state. The
fake is simulated and is never presented as a live or durable adapter.
