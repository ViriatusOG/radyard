# `radyard.monitor`

The runtime implements the version 1 monitor service with mutex-protected
in-memory samples, throughput, inventory, and engine-log positions. `Runtime`
requires `std.sys.Fs` for live discovery from `/sys/class/drm` and `/dev/kfd`;
tests can provide `std.sys.MemFs` instead.

Discovery reads PCI addresses, AMD driver/vendor/device identifiers, render-node
names, and optional VRAM capacity from sysfs. It does not assume a GPU count,
model, ordering, or stable ID. A card without `/dev/kfd` or the `amdgpu` driver is
reported as failed rather than silently omitted. VRAM capacity is zero when the
kernel does not expose `mem_info_vram_total`.

The SQL migration defines monitor-owned tables for a future database adapter.
This phase does not claim that the in-memory runtime has applied or persisted to
SQLite, and it does not call Radiance directly; engine adapters supply samples
and log records through the public API.
