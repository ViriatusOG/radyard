# `radyard.app.api.v1`

Version 1 public application façade. The web layer depends on this contract rather than domain runtimes
or tables. Phase 1 declares dashboard, models, presets, keys, updates, restore, benchmark, and harness
use-case probes; every operation is explicitly unimplemented until a real composition root provides it.
