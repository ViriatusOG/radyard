# `radyard.web`

Option B server-rendered HTML + HTMX shell with embedded CSS and a minimal inline enhancement script.
There is no Node/npm build or runtime dependency and no external runtime asset URL. Native forms remain
usable when JavaScript is unavailable. Dynamic text and attributes use Blood's escaped HTML builders.

Routes are declared in `src/runtime.blood` and exposed through `radyard.web.api.v1.WebRoutes.route_table()`:

- Public: `GET /setup`, `POST /setup`, `GET /login`, `POST /login`, `GET /theme/light`,
  `GET /theme/dark`, `GET /health`.
- Authenticated workspace: `GET /`, `GET /models`, `GET /presets`, `GET /updates`, `GET /restore`,
  `GET /connect`, `GET /api`, and `POST /logout`.
- CSRF-checked mutations: `POST /models/search`, `/models/load`, `/models/unload`, `/presets/apply`,
  `/updates/check`, `/updates/apply`, `/restore/create`, `/restore/restore`, `/connect/keys`.

Sessions and CSRF tokens use `Secure; HttpOnly; SameSite=Lax; Path=/` cookies. Every protected handler
checks the app-façade permission; mutations also check the session CSRF token and its cookie. Domain
mutations currently return an explicit `501 Operation unimplemented` response.

The SQL migration remains a placeholder; this package does not own auth sessions or domain records.
