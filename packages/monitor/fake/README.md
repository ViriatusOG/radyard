# `radyard.monitor.fake`

Deterministic in-memory implementation of the complete monitor contract. Each
`provide { radyard.monitor.fake.Fake }` block starts with fresh state.

`radyard.monitor.fake.FakeControl.load_count(count)` creates fake inventories for
any positive count, including the required 1, 2, 3, 4, and 8 card cases. Fake PCI
addresses and render-node names are stable within the fake, VRAM sizes vary by
position, and every multi-card inventory marks its last card failed. The layer
reports `Simulated`, never `Ready`.
