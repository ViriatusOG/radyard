# `radyard.web`

Option B server-rendered HTML shell with embedded CSS. Native URL-encoded forms submit to full-page routes.
There is no Node/npm build or runtime dependency and no external runtime asset URL. Native forms remain
usable when JavaScript is unavailable. Dynamic text and attributes use Blood's escaped HTML builders.

Routes are declared in `src/runtime.blood` and exposed through `radyard.web.api.v1.WebRoutes.route_table()`:

- Public: `GET /setup`, `POST /setup`, `GET /login`, `POST /login`, `GET /theme/light`,
  `GET /theme/dark`, `GET /health`.
- Authenticated workspace: `GET /`, `GET /models`, `GET /presets`, `GET /updates`, `GET /restore`,
  `GET /plugins`, `GET /connect`, `GET /api`, and `POST /logout`.
- CSRF-checked mutations: `POST /models/search`, `/models/load`, `/models/unload`, `/presets/apply`,
  `/updates/check`, `/updates/apply`, `/restore/create`, `/restore/restore`, `/connect/keys`.
  Phase 6 appends `/plugins/sources`, `/plugins/trust`, `/plugins/install`, `/plugins/compatibility`,
  `/plugins/activate`, `/updates/configure`, `/updates/schedule`, `/updates/approve`, `/updates/run`,
  `/connect/revoke`, `/connect/policy`, `/connect/usage`, and `/gateway/proxy` without changing route IDs
  0–28.

Phase 8 appends playground routes 62–66 and backup routes 67–70 without changing existing IDs. `GET /backups`
and the CSRF-checked `POST /backups/export`, `/backups/inspect`, and `/backups/import` routes all require
`ManageRestores`. Export returns the portable archive as a download; inspect and import accept size-capped
standard Base64. Import verifies metadata/checksums and registers a snapshot, while restore remains separate.

Routes 85–90 under `/v1` serve other apps with an API key instead of a session. They answer errors as JSON and never
redirect. See `src/apps.blood`.

Routes 91–97 append `GET` and `POST /settings/password`, `POST /presets/clone`, `/presets/delete` and `/models/files`,
and `GET` and `POST /settings/backup`. A backup needs the Admin role and the administrator's password. Preset changes
are checked against the preset's own name, so an account can hold the permission for one preset only.

Sessions and CSRF tokens use `Secure; HttpOnly; SameSite=Lax; Path=/` cookies. Every protected handler
checks the app-façade permission; mutations also check the session CSRF token and its cookie. Domain
mutations use app-façade DTOs and typed errors. Unsupported live adapters produce explicit failures;
fake compositions are labeled `Simulated` and `Volatile` in pages and mutation responses.

Responses include CSP, `X-Content-Type-Options`, `X-Frame-Options`, `Permissions-Policy`, referrer, and
cache-control headers. Backup route tests cover download headers, Base64 validation, checksum errors, escaping,
CSRF, and the `ManageRestores` permission boundary.

The SQL migration remains a placeholder; this package does not own auth sessions or domain records.
