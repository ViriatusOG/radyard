# `radyard.models.fake`

Deterministic offline effects and a composite `Fake` layer for contract and behavior tests. The
fake transport returns typed Hugging Face-like results and bounded chunks; the fake filesystem is
in-memory; the fake checksum uses deterministic BLAKE3 (and an explicitly fake SHA-256 value); the
fake token cipher is reversible test cryptography; and the clock is fixed.

`Fake` composes `radyard.models.runtime.Runtime` with those effects. It makes no real internet,
GPU, host-filesystem, database, or durable-persistence claim. Runtime status remains simulated and
its network/persistence capabilities remain explicitly unsupported/unimplemented.

The tests cover search DTOs and estimates, offset resume and full-file checksum verification,
checksum mismatch failure, path traversal, gated tokens without secret audit logging, preset-safe
deletion, and active-download deletion guards.
