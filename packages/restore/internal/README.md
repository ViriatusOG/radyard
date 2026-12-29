# `radyard.restore.internal`

Private, deterministic state transitions shared by the volatile runtime and fake. This package
contains the pure journal model and injected-effect orchestration. It contains no durable-persistence
claim; host effects are limited to the public participant, backup, health-gate, and artifact contracts.
