# `radyard.app.api.v1`

Version 1 public application façade. The web layer depends on this contract rather than domain runtimes
or tables. It contains the existing domain status probes plus web-facing authentication DTOs, permission
checks, and presentation-neutral view models.

The server composition root adapts `radyard.auth.api.v1` services to these DTOs. Web code does not import
the auth package directly. Domain view methods return `Unimplemented` until their corresponding modules
are composed; no placeholder runtime value is presented as live data.
