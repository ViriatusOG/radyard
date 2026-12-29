# `radyard.radctl`

Standalone SSH administration CLI for the public restore contract. It does not
start or depend on the web application.

## Usage

```text
radctl [--simulated] restore SNAPSHOT_ID
radctl [--simulated] snapshot [OPTIONS] DATABASE_PATH
radctl [--simulated] snapshots
radctl [--simulated] status
radctl [--simulated] rollback
radctl [--simulated] health SNAPSHOT_ID
radctl --help
```

Run `radctl snapshot --help` for the required snapshot metadata options. The
default composition root uses the restore runtime with explicit unsupported
participant, health-gate, database-backup, and artifact-store adapters. Thus a
snapshot request fails with a typed diagnostic instead of silently succeeding
with fake data. The runtime is volatile and durable journal migration is
unsupported until a durable store and live adapters are composed.

`--simulated` selects the deterministic in-memory fake root. It prints a
simulated/volatile warning and is intended for contract demonstrations and
tests, not as evidence of a live host restore.

## Exit codes

- `0`: command completed successfully (including an explicitly simulated one).
- `1`: restore, health, or I/O operation failed; a non-completed restore result
  also exits `1`.
- `2`: command-line usage error, including invalid numeric arguments.
- `3`: an explicitly unsupported persistence or backup adapter was required.
