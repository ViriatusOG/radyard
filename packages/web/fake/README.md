# `radyard.web.fake`

Deterministic in-memory layers for contract and route tests. `Fake` implements the web API contract;
`FakeApp(setup_required)` implements the app façade with setup, admin/viewer sessions, CSRF tokens, and
explicit permission denials for the viewer. Its Phase 6 gateway, plugin, and update values are deterministic
and labeled `Simulated`/`Volatile`; these layers are test-only and do not claim persistence or live domain
readiness.
