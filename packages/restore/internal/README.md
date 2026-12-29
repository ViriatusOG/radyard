# `radyard.restore.internal`

Private, deterministic state transitions shared by the volatile runtime and fake. This package
contains the pure journal model and injected-effect orchestration. It contains no durable-persistence
claim; host effects are limited to the public participant, backup, health-gate, and artifact contracts.

Snapshot captures retain the exact online database image in volatile state for later export. The
backup codec validates the versioned JSON envelope, safe relative entry paths, BLAKE3 entry and
whole-archive checksums, metadata counts/sizes, and fragment payloads before import publishes a
snapshot. Retention removes retained snapshot images with their metadata.
