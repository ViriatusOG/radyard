# `radyard.harness.internal`

Private volatile state and pure transitions for the harness domain. A durable adapter must persist
these transitions in harness-owned tables; this package does not own or query another module's tables.

`HarnessState` holds adapter manifests, installations, profiles, plugins, sessions/user data,
snapshots, and participant groups. Pure functions enforce admin/use permissions, safe external paths,
release checksums, versioned transitions, plugin lockfiles, scoped snapshots, and restore preservation.
The runtime owns effect ordering; these functions own deterministic state transitions.
