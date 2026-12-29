# `radyard.auth` runtime

The volatile bundle is `radyard.auth.runtime.Runtime`. It implements all methods of
`radyard.auth.api.v1.AuthService`, `SessionService`, `AuditService`, and `PermissionService`.

## Composition

The runtime has a mutex-protected volatile in-memory state and declares:

```text
needs { radyard.auth.api.v1.PasswordService, std.sys.Clock, std.sys.Random }
caps  { .Clock, .Random, .Fs }
```

A composition root provides those services. For the live password boundary it also provides
`std.mem.Arena`, `radyard.auth.argon2.Argon2C`, and `radyard.auth.argon2.Live`, together with
`std.sys.Clock.Live` and `std.sys.Random.Live`. Web/app libraries consume only `api/v1`; the
composition root is the place that wires `Runtime` and the argon2 layer.

The runtime implements first-run setup with expiring one-time tokens, no default password, local
users and roles, individual/global and exact-model permissions, deny-by-default authorization,
hashed bearer-token lookup, CSRF verification, expiration/revocation, login throttling, audit
records, and last-active-admin protection. Deactivating a user revokes their sessions.

## Account storage

The web server composes `FileAccounts(path)` and `AccountRuntime` with the host filesystem. The file contains the version, users with password hashes, grants and the next identifier. Changes are made to a candidate state under the mutex. Only a successful save publishes the new state. A missing file starts setup. A read or validation failure blocks startup.

Keep the directory private and run a single server per directory. Sessions, setup tokens, audit records and rate counters are process-local. This adapter does not run SQL migrations.
