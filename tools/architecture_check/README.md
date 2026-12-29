# Radyard architecture check

`tools/architecture_check` is a development/CI-only Blood package. It checks the
actual workspace rather than trusting the architecture document. Run it from the
repository root with:

```sh
blood run tools/architecture_check/src/main.blood -- "$PWD"
```

The optional first argument is the workspace root; it defaults to the current
directory. The checker uses only Blood's standard library and needs no GPU,
network, Node, npm, Docker, Python, or database.

## Checks

- Reads `workspace.blood`, expands the supported `/*` and `/**` member
  patterns, and rejects packages outside the declared workspace.
- Builds the production package graph from `package.blood` dependencies and
  topologically sorts it, reporting dependency cycles.
- Requires every documented domain module to have `api/v1`, `runtime`, `fake`,
  migration SQL, API/runtime READMEs, and API contract tests. It also checks the
  application façade contract.
- Rejects production references to another module's runtime, fake, migrations,
  or executable package. Blood 0.0.26 has no source `import` declarations: a
  qualified reference such as `radyard.core.api.v1.Config` is treated as the
  source dependency, while `deps`/`test_deps` in `package.blood` provide the
  graph edges. Test-only dependencies are excluded from the production graph.
- Enforces the module dependency table and the special web boundary: web may
  use only its own API, `radyard.app.api.v1`, and external rendering packages.
- Rejects library imports of `apps/server` or `apps/radctl` and unversioned API
  package names.
- Scans migration SQL for table prefixes owned by other modules, covering
  foreign keys, joins, and direct queries.

Each diagnostic has the form `file:line: module: target: message`. The process
exits nonzero when any diagnostic is emitted. The checker intentionally uses a
small textual lexer for the Blood manifest/source formats; it does not replace
the compiler's own type and ownership checks.
