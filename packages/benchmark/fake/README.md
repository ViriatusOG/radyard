# `radyard.benchmark.fake`

Deterministic in-memory composition for benchmark contract and behavior tests. `Fake` combines
the volatile runtime with:

- `FakeSubprocess`: pinned fake BetterBench metadata, typed metrics, AB output, and cancellation;
- `FakeTransport`: a fake OpenAI-compatible `/v1/chat/completions` warmup endpoint;
- `FakeModelControl`: fake load/unload state with an initially loaded model for restoration tests;
- `FakeFileSystem`: in-memory retained artifact storage;
- `FakeClock`: a fixed timestamp source.

The fake pins are test metadata, not claims about a live BetterBench, Python, numpy, engine, or
GPU installation. No socket, subprocess, host filesystem, network, or internet is used by the
behavior tests.

`fake_tests.blood` covers quiet-GPU review/confirmation, request blocking and cancellation,
multiple presets, provenance notes, retained untrusted artifacts, history, sequential noise and
corpus labels, AB gating/pairing, sequential tuning restoration, and fake-server warmup.
`benchmark_contract_tests.blood` in `api/v1` covers public validation, argv, status, and comparison
contracts. `runtime/benchmark_tests.blood` covers explicit unsupported live/durable adapters.

The scoped verification commands use Blood 0.0.26 with external package/cache/database paths:

```sh
B=/mnt/data/dsh/workspaces/hugo/projects/radyard/.research/toolchain/blood-0.0.26/blood
LLVM=/mnt/data/dsh/workspaces/hugo/projects/radyard/.research/blood-web-tests/toolchain-local/usr/lib/llvm-22/bin
export BLOOD_PKG_CACHE=/tmp/radyard-benchmark-pkgs
export BLOOD_CACHE_DIR=/tmp/radyard-benchmark-cache
export BLOOD_CC="$LLVM/clang" BLOOD_WASM_LD="$LLVM/wasm-ld"
export PATH="$LLVM:$PATH" BLOOD_TOOLCHAIN_AUTO=0
"$B" pkg fetch
BLOOD_OFFLINE=1 "$B" --db /tmp/radyard-benchmark-db check --offline \
  radyard.benchmark.api.v1 radyard.benchmark radyard.benchmark.fake
BLOOD_OFFLINE=1 "$B" --db /tmp/radyard-benchmark-db test --offline --engine native \
  radyard.benchmark.api.v1 radyard.benchmark radyard.benchmark.fake
```

The `pkg fetch` step only materializes the existing lockfile dependencies into the external
cache. Check and test are offline. No install script, sudo, deletion, or root lockfile edit is
required. Live subprocess, transport, model-control, filesystem, clock, durable SQL, and restore
adapters remain unsupported until explicitly composed.
