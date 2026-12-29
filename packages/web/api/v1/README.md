# `radyard.web.api.v1`

Version 1 public contract for the server-rendered routes. `WebRoutes.route_table()` returns each method,
path, and required app-façade permission; public routes use `Option.None`. The runtime dispatcher uses the
same table to register routes, so the contract and HTTP router cannot drift independently.

The optional `ui.web` presentation adapter remains outside this contract and is not required by the
server-rendered shell.
