# `radyard.auth.fake`

`radyard.auth.fake.Fake` is a bundle for isolated contract tests. It combines the real domain
runtime with a deterministic password service, `std.sys.Clock.Test`, and
`radyard.auth.runtime.DeterministicRandom`. Each `provide { radyard.auth.fake.Fake }` creates fresh
state and distinct deterministic tokens; it does not use the live C library or operating-system clock.

The bundle implements every public auth service method. `AuthService.status()` reports `Simulated`
and `persistence()` remains `Unsupported`. Tests can advance `std.sys.Clock.TestControl` to exercise
expiration without sleeping.

The fake package declares only `.Clock` and `.Random` capabilities and depends on the auth runtime
and public API. It is test infrastructure, not a production persistence implementation.
