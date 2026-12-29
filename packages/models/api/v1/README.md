# `radyard.models.api.v1`

Version 1 public contract for Hugging Face search, pinned downloads, gated tokens, fit estimates,
and the local model library. The package contains DTOs, narrow effect services, pure validation and
estimate helpers, and contract tests; it does not contain runtime state or host adapters.

## Services

- `ModelTransport`: `search(SearchQuery)`, `resolve(repo_id, revision)`, and chunked
  `download(repo_id, commit, file_path, token, offset, max_bytes)`.
- `ModelFileSystem`: `read`, `write`, `append`, `remove`, and `size` using validated paths.
- `ChecksumService.digest(algorithm, data)` and `TokenCipher.encrypt/decrypt` are injected effects.
- `ModelService`: `status`, `persistence`, `network`, `search`, `resolve`, and `estimate`.
- `ModelDownloadService`: `queue`, `get_download`, `list_downloads`, `start_download`,
  `pause_download`, `resume_download`, `advance_download`, and `cancel_download`.
- `ModelTokenService`: `set_token`, `token_status`, `clear_token`, and `token_audit`.
- `ModelLibrary`: `list_library`, `register_preset`, `unregister_preset`, and `delete`.

All fallible operations use the closed `ModelsError` type. `ModelSearchResult.commit` is a resolved
40-character commit revision, not a mutable branch name. `FitEstimate.is_estimate` is always true;
capacity values are conservative estimates, not measurements. Public token metadata and audit
records contain no plaintext token or ciphertext.

## Compatibility

The API schema version is independent of application releases and SQLite migration numbers. Add
new DTO fields or operations compatibly within `api/v1`; remove or replace a contract only through
an explicit API revision. Runtime and fake packages implement these services without importing
each other's internals across module boundaries.
