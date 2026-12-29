# `radyard.core.fake`

The public `radyard.core.fake.Fake` layer implements the same `CoreApi`, `Config`, `Logger`,
`EventBus`, and `JobQueue` contracts as the runtime. Each `provide { radyard.core.fake.Fake }`
creates isolated in-memory state, making contract tests deterministic and independent of host
capabilities. Its status is `Simulated`; durable status remains `Unimplemented` and durable
migration fails with `CoreError.Unsupported`.
