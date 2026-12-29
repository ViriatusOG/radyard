# `radyard.gateway`

Volatile, mutex-protected implementation of the gateway v1 services. `Runtime.status()` is `Ready`
for the domain behavior, while `persistence()` is `Unsupported` and `migrate()` returns
`GatewayError.Unsupported`; volatile state is not represented as durable storage.

## Required composition effects

Provide `ApiKeyHashService`, `GatewayTransport`, `std.sys.Clock`, and `std.sys.Random`. The
`UnsupportedAdapters` bundle supplies explicit failing hash/transport implementations for composition
roots that do not have live adapters. A production HTTP/SSE/WebSocket adapter must implement the
pull-based transport port and propagate client cancellation to upstream work.

The SQL migration defines gateway-owned key, scope, quota, and usage tables for a future durable
adapter. It has not been applied by this runtime. No real network, GPU, internet, or database is
required by the domain tests.
