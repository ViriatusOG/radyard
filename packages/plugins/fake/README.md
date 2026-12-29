# `radyard.plugins.fake`

Deterministic in-memory implementation of the complete plugin workflow. Each `provide { Fake }` gets fresh
state and requires no GPU, network, filesystem, database, clock, or install script.

`FakeNativePluginHost` records install/activation requests and can be made to fail through
`FakeNativeHostControl`. `FakeRadInfoPlugins` records rad-info requests and exposes deterministic engine,
plugin, and failure metadata through `FakeRadInfoControl`. The fake uses the real runtime and internal state
transitions, with only the operation status changed to `Simulated` and persistence reported as `Volatile`.

`fake_tests.blood` covers admin and trust enforcement, admin-only native installation, checksum rejection,
versioned external paths, GPU/ROCm/glibc release selection, source fallback, rad-info incompatibility, and
activation state. The runtime tests separately cover explicit unsupported live and durable adapters.
