# `radyard.benchmark`

Volatile BetterBench domain runtime. `Runtime` implements `radyard.benchmark.api.v1.BenchmarkService`
and reports `Simulated`, `Volatile`, `Unimplemented` live status, and `Unsupported` durable status.
It does not claim a live BetterBench process, network connection, GPU, host filesystem, clock, or
SQL migration.

## Effects and state

The runtime owns an in-memory `radyard.benchmark.internal.BenchmarkState` protected by a mutex.
The following public ports are injected at the composition root:

- `BenchmarkClock` for timestamps;
- `BetterBenchSubprocess` for pinned environment metadata, run/AB execution, and cancellation;
- `BenchmarkTransport` for OpenAI-compatible warmup requests and cancellation;
- `BenchmarkModelControl` for fleet snapshots and load/unload operations;
- `BenchmarkFileSystem` for retained artifact writes and reads.

`UnsupportedAdapters` provides explicit unsupported implementations for tests and early server
wiring. A missing or unsupported adapter returns a typed `BenchmarkError`; it is never silently
reported as a successful host operation.

## Lifecycle and safety

1. `prepare_run` validates the model/preset selection and creates an `AwaitingConfirmation` run
   with a quiet-GPU review of affected users, models, and stable PCI cards.
2. `confirm_run` requires the matching explicit confirmation, changes the run to `Running`, and
   blocks new admissions on the tested cards.
3. `execute_run` performs warmup and one BetterBench subprocess invocation per preset, retaining
   `results.json` and untrusted HTML report metadata/paths through the filesystem port.
4. `cancel` marks awaiting/running work `Cancelled`, invokes subprocess/transport cancellation
   where applicable, and releases card blocks.
5. `tuning_queue` expands presets one at a time and records load, warmup, benchmark, unload, next,
   and restore steps. Models loaded before the queue are restored after the selected model is
   unloaded.

`run_ab` invokes BetterBench AB only when both endpoints are simultaneously loadable under equal
conditions. Sequential results and comparisons are labeled unpaired; small differences are
labeled possibly noise. Corpus-version mismatches produce warnings.

## Persistence and artifacts

`migrations/0001_init.sql` defines benchmark-owned tables for runs, results, reports, comparisons,
and quiet-card blocks. It is not applied by this volatile runtime; `migrate` returns
`PersistenceUnsupported`. Artifact paths are benchmark-owned relative paths. A durable composition
root must provide SQL and filesystem adapters, external cache/database paths, and a restrictive
report-serving policy. No root lockfile or other module's tables are required by this package.

## Verification

The deterministic fake composition covers contract and behavior tests without network, GPU, or
internet. See `packages/benchmark/fake/README.md` for the exact offline Blood commands and the
remaining live/durable limitations.
