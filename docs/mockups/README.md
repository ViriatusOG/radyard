# Radyard UI mockups

Phase 1 design options for the Radyard frontend. Open any HTML file directly in a browser; there is no backend, build step, Node/npm dependency, external asset, or application code. Each option is a standalone document with anchor navigation for all four core workflows and a CSS-only light/dark theme switch.

## Options at a glance

| Option | Navigation | Density | Default theme | Visual style | Best initial fit |
| --- | --- | --- | --- | --- | --- |
| [Option A — Command deck](option-a.html) | Sticky left sidebar | High: compact metrics and tables | Dark, with a light switch | Cyan-accented operations console | Dense fleet administration |
| [Option B — Editorial workspace](option-b.html) | Horizontal top navigation | Medium: generous spacing and rounded panels | Light, with a dark switch | Warm, editorial cards and typography | Approachable operator dashboard |
| [Option C — Terminal workspace](option-c.html) | Compact segmented top navigation | Very high: monospace telemetry and tight rows | Dark, with a light switch | Terminal-inspired, square-edged panels | Data-heavy monitoring and quick scanning |

## Option A — Command deck

- **Navigation:** a persistent left sidebar keeps the four workflows visible while scrolling. This is useful for an admin tool, but consumes horizontal space on narrow screens.
- **Density:** high. GPU telemetry, model state, and engine status are designed to be scanned together; the trade-off is less visual breathing room.
- **Theme:** dark by default with a CSS-only light-theme switch. The dark treatment suits a server console, while the light option improves readability in bright rooms.
- **Blood `ui.web` suitability:** the dense dashboard and card grid could be reproduced as a WebAssembly interface, but semantic HTML tables, forms, and readonly copy fields are simpler to verify in server-rendered HTML. The findings note that ordinary canvas labels and visual Blood tables are not generally selectable like native HTML text.
- **Server-rendered HTML suitability:** strong. The sidebar, semantic tables, native inputs, and anchor links map directly to server-rendered HTML with HTMX and embedded CSS; no client-side framework is needed for the mockup behavior.

## Option B — Editorial workspace

- **Navigation:** horizontal pill navigation at the top is easy to understand and leaves the content width available. It requires less persistent chrome than a sidebar, but gives less immediate context while reading a long page.
- **Density:** medium. Larger headings, spacing, and rounded panels make the workflows feel less like a monitoring console; this can slow down comparison of dense telemetry.
- **Theme:** light by default with a CSS-only dark switch. The warm light treatment is the most approachable option, while the dark alternative supports lower-light use.
- **Blood `ui.web` suitability:** possible, but the larger layout and native `details` interactions would need real-browser verification. Its semantic HTML controls are a useful baseline if `ui.web` is later selected.
- **Server-rendered HTML suitability:** strongest for a progressive, accessible default. Native forms, readonly inputs, anchor links, and `details` elements work with server-rendered HTML and minimal HTMX enhancement.

## Option C — Terminal workspace

- **Navigation:** a compact segmented top bar reinforces the terminal metaphor and keeps navigation close to the content. It is fast to scan, but less immediately labeled than the other options.
- **Density:** very high. Monospace labels and tight tables favor operators comparing values; the trade-off is a steeper visual style and reduced readability for long prose.
- **Theme:** dark by default with a CSS-only light switch. The high-contrast accent palette suits monitoring, while the light alternative provides a more conventional admin appearance.
- **Blood `ui.web` suitability:** a reasonable candidate for a monitoring-heavy screen, provided text selection, semantic tables, and browser E2E checks pass. The findings already identify real-browser and selection/accessibility work as remaining gates.
- **Server-rendered HTML suitability:** strong and low-risk. The layout needs only static HTML/CSS for the mockup; HTMX can add updates later without a Node/npm build step.

## Workflow coverage in every option

Each HTML file contains these linked sections:

- `#dashboard`: multi-GPU cards with sample PCI addresses, VRAM, temperature, power, loaded models, request counts, and engine/plugin health.
- `#models`: Hugging Face search results, a local model library, a preset editor, and a YAML diff.
- `#updates`: an engine/plugin ABI compatibility set, blocked candidate explanation, restore points, and one-click rollback affordances.
- `#api`: a connect-an-app panel with readonly copyable base URL and API key fields, a curl example, scopes, limits, and expiry.

All values are realistic placeholders. GPU inventory is sample data; the eventual application must detect cards and stable PCI identifiers at runtime rather than hard-code them.

## Rendering recommendation and verification scope

The Phase 0 findings recommend **server-rendered HTML + HTMX + embedded JS/CSS as the default frontend**, with Blood `ui.web` remaining conditional on real-browser, selection/accessibility, and packaging checks. These mockups deliberately avoid requiring JavaScript so the layout and navigation can be reviewed independently of that decision.

The theme switch uses the CSS `:has()` selector and the native checkbox state; browsers without `:has()` support retain the default theme. Buttons are visual mockup affordances, not backend actions. Readonly inputs can be selected and copied manually, and the `details` disclosures in options B and C work natively.
