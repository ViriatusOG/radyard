# `radyard.core.internal`

Shared core-owned state transitions used by the runtime and fake layers. This package is not a
public module API: callers use `radyard.core.api.v1` services. It declares no host capabilities and
contains no SQL or cross-module persistence access.
