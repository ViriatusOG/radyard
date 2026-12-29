# `radyard.engine.fake`

`Fake` composes the real runtime with an in-memory `FakeTransport` and `FakeInventory`. Each
`provide` gets fresh state and needs no GPU, socket, clock, or internet.

`FakeRadianceControl` configures API keys, remote-dashboard access, health, fleet JSON, reload
refusals, and request logging. `FakeInventoryControl.set_count(count)` generates synthetic
inventories for any requested count. The contract tests exercise 1, 2, 3, 4, and 8 cards with
mixed VRAM sizes, unique PCI addresses, and failed cards.

The fake implements the inspected authorization rules: exact public health/ping/dashboard paths,
Bearer and `X-Api-Key` credentials, keyless loopback/Host/Origin checks, and read-only remote
dashboard access. It is a contract fake, not a live Radiance integration test.
