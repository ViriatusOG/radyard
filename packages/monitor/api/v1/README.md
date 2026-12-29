# `radyard.monitor.api.v1`

Version 1 public contract for GPU inventory, metric and throughput samples, engine
log streams, and fleet snapshots. The contract version is independent of application
release versions and SQLite migration numbers.

Card IDs are stable PCI addresses. Metric timestamps are nanoseconds and query
`after_ns` is exclusive. A query with an empty card ID returns all cards; a limit of
zero means unlimited. Throughput rates use milli-tokens/second, temperature uses
millicelsius, and power uses microwatts so values remain deterministic integers.

The supplied runtime is an in-memory service with live sysfs inventory discovery;
it does not claim a database-backed or Radiance HTTP integration. The fake layer is
explicitly `Simulated`.
