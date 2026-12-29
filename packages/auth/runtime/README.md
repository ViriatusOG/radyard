# `radyard.auth` runtime

The public layer is `radyard.auth.runtime.Runtime`. It implements all methods of
`radyard.auth.api.v1.AuthService`, `SessionService`, `AuditService`, and `PermissionService`.

## Composition

The runtime has a mutex-protected volatile in-memory state and declares:

```text
needs { radyard.auth.api.v1.PasswordService, std.sys.Clock, std.sys.Random }
caps  { .Clock, .Random }
```

A composition root provides those services. For the live password boundary it also provides
`std.mem.Arena`, `radyard.auth.argon2.Argon2C`, and `radyard.auth.argon2.Live`, together with
`std.sys.Clock.Live` and `std.sys.Random.Live`. Web/app libraries consume only `api/v1`; the
composition root is the place that wires `Runtime` and the argon2 layer.

The runtime implements first-run setup with expiring one-time tokens, no default password, local
users and roles, individual/global and exact-model permissions, deny-by-default authorization,
hashed bearer-token lookup, CSRF verification, expiration/revocation, login throttling, audit
records, and last-active-admin protection. Deactivating a user revokes their sessions.

## Persistence limitation

`AuthService.persistence()` returns `PersistenceStatus.Unsupported`. The runtime does **not** open
SQLite, apply migrations, or survive process restart. `migrations/0001_init.sql` is an owned schema
for a later persistent adapter; it is not silently treated as applied. A persistent composition must
not claim durability until that adapter and migration ledger are implemented and tested.
