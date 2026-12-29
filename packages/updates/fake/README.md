# `radyard.updates.fake`

Deterministic in-memory effects for the real updates runtime. `Fake` composes `Runtime` with fake release, artifact, platform, restore, health, and pinned-model layers; `FakeStatus` labels the contract as `Simulated` while retaining volatile persistence and unsupported durable migration.

Controls include `FakeReleaseControl`, `FakeArtifactControl`, `FakePlatformControl`, `FakeRestoreControl`, `FakeHealthControl`, and `FakePinnedModelsControl`. They allow tests to inject releases, actual checksum/signature values, compatibility and apply failures, health failures, and pinned models without network, GPU, clock, or durable storage.

`fake_tests.blood` covers app disabled/first-tag behavior, manual approval and commit, checksum/signature rejection, health rollback, plugin ABI blocking, engine history warnings/versioned prefixes, matching plugin sets, and optional scheduled checks.
