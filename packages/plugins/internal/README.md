# `radyard.plugins.internal`

Private state and pure transition helpers shared by the runtime and deterministic fake. This package depends
only on `radyard.plugins.api.v1`; runtime and fake depend on it, preserving an acyclic package graph.

`PluginsState` holds sources, installations, the next installation ID, and the active installation/home. It is
volatile. A durable adapter must persist equivalent transitions in the plugin-owned migration tables before
publishing them.

The model enforces these invariants:

- source and installation mutations require an authenticated admin principal;
- a source must be explicitly trusted before planning or installation;
- selected artifact digests and host-reported digests are validated before the native host call;
- cache, install, and database paths are absolute external paths outside the engine prefix;
- every installation has a distinct source/version directory and at least one contained `.so` receipt;
- activation requires matching engine identity, rad-info metadata, and plugin metadata;
- a blocked or failed activation leaves the previous active installation unchanged.

The helpers are deterministic and do not perform host I/O. Host effects remain at the runtime boundary.
