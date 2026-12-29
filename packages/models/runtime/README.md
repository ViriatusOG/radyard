# `radyard.models`

Volatile, mutex-protected implementation of the models `api/v1` services. It implements typed
search delegation, queued/resumable download transitions, commit/path/checksum validation,
encrypted-token metadata, fit estimates, library preset references, and safe deletion.

`Runtime` requires injected `ModelTransport`, `ModelFileSystem`, `ChecksumService`, `TokenCipher`,
and `std.sys.Clock` effects. It does not open a socket, GPU, database, or host filesystem itself.
`status()` is `Simulated`, `persistence()` is `Unsupported`, and `network()` is `Unimplemented`.
`UnsupportedAdapters` supplies explicit `ModelsError.Unsupported` failures for compositions that
have no live adapters. A production composition root must provide real adapters and may then report
its own capability status; no live network or durable persistence is claimed by this package.

The library root in this volatile implementation is the relative `models/` path. A durable adapter
should configure an external data directory and apply the migrations in `migrations/` through its
own migration runner. `0001_init.sql` owns sources, revisions, files, downloads, tokens, and audit
records; `0002_library.sql` owns library and opaque preset-reference tables. No migration has been
applied by the in-memory runtime, and no cross-module tables are referenced.

Scoped validation uses Blood 0.0.26 with an external cache/database. The native test command needs
a compatible Clang; the VM engine cannot execute these stateful layers in the current toolchain.
