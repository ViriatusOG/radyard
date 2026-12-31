# `radyard.gateway.api.v1`

Version 1 public contract for per-app API keys, scoped proxying, quotas, and usage. The contract is
implemented by the volatile runtime and deterministic fake; it does not claim a durable database or
live network adapter.

## Services and effects

- `ApiKeyService`: `create`, `list`, `resolve`, `revoke`, `update_policy`, and `connect_app`.
  `IssuedApiKey.raw_key` is returned only at creation/connect time. `ApiKey` contains metadata and
  policy, never plaintext or a stored hash.
- `GatewayService`: `status`, `persistence`, `migrate`, `proxy`, `next`, `finish`, and `cancel`.
  A response with `done == false` leaves an active request; `next` pulls chunks and `cancel` closes it.
  `begin` admits a request whose reply the caller carries itself; `settle` records its usage and frees its place.
- `UsageService`: content-storage toggle, per-key/per-user lists and summaries, and per-user quotas.
- `ApiKeyHashService` and `GatewayTransport` are narrow injected effects. The runtime also injects
  `std.sys.Clock` and `std.sys.Random`.

## Proxy and accounting rules

The allowlisted route families are OpenAI, Anthropic, rerank, embeddings, audio, and image. HTTP,
SSE, and WebSocket protocol values are explicit. Gateway `Authorization`/`X-Api-Key`, host, connection,
and content-length headers are not forwarded upstream. Model scopes are deny-by-default when
`allow_all_models` is false. A zero rate, concurrency, or quota value means unlimited.

Usage records contain route, model, byte counts, estimated tokens, and cancellation metadata. Prompt
and response fields are `None` unless content storage is explicitly enabled. Token counts are deterministic
byte estimates (`ceil(bytes / 4)`), not model-reported usage, except for requests that end with `settle`. Daily quota admission uses the request
estimate; response usage is recorded after transport completion.

The composition root must authorize key administration and supply the authenticated `user_id`; these
DTOs deliberately do not duplicate auth's session and permission APIs.
