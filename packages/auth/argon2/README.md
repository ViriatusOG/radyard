# `radyard.auth.argon2`

This package is the isolated native `libargon2` FFI boundary. Other auth code uses the public
`PasswordService`; it does not call C functions directly.

The manifest links `argon2id_hash_encoded` and `argon2id_verify` on Linux. `Live` implements
`radyard.auth.api.v1.PasswordService` and requires `std.mem.Arena` and `Argon2C`. The high-level
helpers use Argon2id with fixed test-friendly parameters (`t=1`, `m=8` KiB, `p=1`, 32-byte output)
and require a salt of at least 8 bytes. A production composition should review and pin its Argon2id
cost policy before deployment.

Native tests require the manually extracted library directory and Clang toolchain from the workspace;
no install script, sudo, Node, or npm is used. Set `LIBRARY_PATH` and `LD_LIBRARY_PATH` to
`.research/toolchain-local/argon2/usr/lib/x86_64-linux-gnu` when running them. Blood's own crypto is
not used for password hashing or verification.
