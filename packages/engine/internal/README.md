# `radyard.engine.internal`

Private wire DTOs and pure conversion helpers shared by the runtime and fake. The wire types
mirror the inspected Radiance JSON fields and tolerate absent optional telemetry. The public
API remains in `api/v1`; this package is not a second public contract.
