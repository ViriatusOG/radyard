# `radyard.benchmark.api.v1`

Version 1 public contract for BetterBench benchmark runs, retained artifacts, history,
comparisons, tuning, and AB execution. The contract version is independent of the application
release and of the runtime's volatile persistence status.

## Environment and subprocess boundary

`EnvironmentMetadata` records the reviewed BetterBench release `26.12.2.2`, its source URL,
standalone Python and numpy pins, virtual-environment path, and the pyproject requirements
`Python >=3.10` and `numpy >=1.24`. `validate_environment` rejects metadata that is not pinned,
does not use standalone Python, or does not disable BetterBench's update check. These values
are metadata supplied by a composition-root adapter; they are not a live release check or an
install claim.

`BetterBenchSubprocess` is the injected boundary:

```text
environment() -> EnvironmentMetadata fails { BenchmarkError }
run(BetterBenchExecution) -> BetterBenchOutput fails { BenchmarkError }
ab(AbExecution) -> AbOutput fails { BenchmarkError }
cancel(run_id: u64) -> bool
```

`betterbench_argv` exposes the contract argv, including `--endpoint`, `--model`, `--out`,
optional `--api-key`, `--note`, phase flags, `--quick` or `--passes`, and `--no-update-check`.
A live adapter must run BetterBench unmodified in its pinned environment.

## Selection, runs, and quiet GPUs

`BenchmarkRunRequest` selects one pinned `BenchmarkModel` and one or more `BenchmarkPreset`
values. Validation requires matching model identities, immutable 40-character revisions,
non-empty phase/preset lists, stable card IDs, matching tensor-parallel width/card count, and
positive power limits. `PassMode.Quick` requires one pass; full runs carry an explicit pass count.

The run lifecycle is deliberately separate:

```text
prepare_run(request, affected) -> BenchmarkRun
confirm_run(run_id, QuietGpuConfirmation) -> BenchmarkRun
execute_run(run_id) -> BenchmarkRun
cancel(run_id) -> BenchmarkRun
```

A prepared run is `AwaitingConfirmation`. `QuietGpuReview` lists tested cards and affected
users/models. Confirmation blocks new requests on those cards through `admit_request`; execution
and cancellation release the blocks. `BenchmarkClock`, `BenchmarkTransport`, and
`BenchmarkModelControl` are injected effects. The transport is the OpenAI-compatible warmup
seam, and model control adapts the public engine API without cross-module table access.

`build_run_note` attaches BetterBench release, preset name/version, engine commit, plugin version,
model revision, cards, tensor-parallel width, and power limit to every subprocess invocation.

## Retained artifacts, history, and comparisons

`RetainedReport` retains `results.json` and HTML report content, relative paths, byte counts,
and an explicit untrusted/sandboxed serving policy. `BenchmarkService.get_reports` returns the
retained metadata; the web layer must use a sandboxed iframe or an allowlist sanitizer.

`history`, `list_runs`, and `get_run` expose volatile history. `compare_results` produces
side-by-side rows with pairing and noise labels. Sequential comparisons are `Unpaired`; small
sequential differences are `PossiblyNoise`; AB comparisons are `Paired`. Corpus mismatches and
unpaired metrics produce explicit warnings.

`run_ab` accepts an `AbRequest` only when `simultaneously_loadable` and `equal_conditions` are
both true and confirmation is present. It calls the injected `ab` subprocess operation rather
than silently substituting two sequential runs.

`tuning_queue` expands every selected preset into a sequential load, warmup, benchmark, unload,
and next sequence, then restores models that were loaded before the queue.

## Status and compatibility

`BenchmarkService.status`, `live_status`, `persistence`, `durable_status`, and `restore_status`
make implementation capabilities visible. The supplied runtime is simulated and volatile;
live subprocess/transport/model/filesystem/clock adapters and durable migration are explicitly
unsupported until composed by the application. Implementations must preserve this API or move
to a new versioned API package.
