# `radyard.restore.internal`

Private, deterministic state transitions shared by the volatile runtime, durable runtime, and fake. This package
contains the pure journal model and injected-effect orchestration. It contains no durable-persistence
claim; host effects are limited to the public participant, backup, health-gate, artifact, and internal
journal contracts.

The internal `RestoreJournal` service and versioned/checksummed codec are persistence boundaries,
not a claim that a journal is composed. `radyard.restore.filesystem` provides an opt-in atomic
filesystem implementation; SQL migrations remain a separate future adapter boundary.

Snapshot captures retain the exact online database image in volatile state for later export. The
backup codec validates the versioned JSON envelope, safe relative entry paths, BLAKE3 entry and
whole-archive checksums, metadata counts/sizes, and fragment payloads before import publishes a
snapshot. Retention removes retained snapshot images with their metadata.
