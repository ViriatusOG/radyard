# Radyard approved UI design

Status: **approved by the user on 2026-12-29 for Phase 1 implementation.**

## Selected option

**Option B — Editorial workspace.** The approved static reference is [mockups/option-b.html](mockups/option-b.html), with the side-by-side trade-off comparison in [mockups/README.md](mockups/README.md).

## Design decisions

- **Navigation:** horizontal top navigation with Overview, Models & presets, Updates & restore, and Connect an app. The brand links back to the dashboard.
- **Density and layout:** medium density, generous spacing, rounded panels, and readable semantic HTML tables/forms. This favors an approachable operator workflow over a dense monitoring console.
- **Theme:** light by default with a CSS-only dark-mode switch. The final application must provide an accessible persistent theme preference rather than relying only on the mockup's visual switch.
- **Rendering:** server-rendered HTML + HTMX + minimal embedded JavaScript/CSS, with zero Node/npm build step and zero Node/npm runtime dependency. Native forms, semantic tables, readonly copy fields, links, and `details` disclosures are the baseline.
- **Optional `ui.web`:** remains a separate presentation adapter behind a feature flag. It must use the same public app API and does not become the sole frontend until browser, selection/accessibility, and packaging gates pass.
- **Workflow coverage:** dashboard/multi-GPU telemetry; Hugging Face search and local library; typed preset editing and YAML diff; engine/plugin compatibility and restore/rollback; API key creation and copyable connection/curl examples.

## Implementation constraints

- All mockup values are placeholders. Runtime GPU inventory, stable PCI identifiers, model state, engine/plugin compatibility, and API credentials must come from the application APIs.
- The built-in Radiance dashboard remains available for its existing fleet/performance views. Radyard adds the missing administration and workflow views rather than silently replacing them.
- Server-side authorization is required for every route; hiding controls in the UI is not an authorization boundary.
- Untrusted model names, reports, and other external content must be escaped or sanitized. BetterBench HTML reports require an allowlisted summary, escaped text, or a restrictive sandboxed iframe with CSP.
- The optional browser runner is dev/CI-only and is not a target runtime or build dependency.

## Verification status

The three static options were validated with Python `HTMLParser`: required section IDs and anchors, theme controls, zero scripts, and zero external resources passed for all three files. `git diff --check` passed. These were static design checks only; no browser or backend runtime test is claimed.
