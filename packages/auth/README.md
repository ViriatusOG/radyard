# Radyard auth module

This directory contains the versioned public contract, volatile runtime, deterministic fake, owned
schema, and isolated libargon2 FFI boundary. Only `api/v1` is public to other modules.

## Composition-root contract

```text
Public API:       radyard.auth.api.v1
Live services:    radyard.auth.runtime.Runtime
Password service: radyard.auth.argon2.Live
Ffi service:      radyard.auth.argon2.Argon2C
Test bundle:      radyard.auth.fake.Fake
```

The live root provides `Runtime`, `Live`, `Argon2C`, `std.mem.Arena`, `std.sys.Clock.Live`, and
`std.sys.Random.Live`. The runtime itself grants only `.Clock` and `.Random`; the API package grants
no production host capabilities. The fake grants `.Clock` and `.Random` for its deterministic layers.

## Current limitations

- SQLite persistence is unsupported; runtime data is volatile and `persistence()` returns
  `PersistenceStatus.Unsupported`.
- The migration is a schema definition, not an applied or tested persistent migration.
- Secure cookie attributes, reverse-proxy TLS, CSRF form handling, and route registration remain
  responsibilities of the web/server composition root. The auth API supplies session and CSRF primitives.
- The fixed Argon2id parameters are a starting policy, not a reviewed production cost benchmark.
