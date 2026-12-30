# Radyard workspace review

Design proposal for the web screens at `e6cc3ea`. The findings come from the rendered form definitions, routes, permission checks and current workflow tests. They are a design review, not usability research. No production screens or permissions change with this proposal.

## The main problem

The current top bar asks people to choose between 11 modules. Many pages then put a runtime table beside a stack of independent forms. A person trying to run a model has to understand the internal boundaries between search, download, presets, model controls, keys and chat. The interface should keep the selected model with them through each step.

## Where each task belongs

| Current area | Proposed location | What belongs there |
| --- | --- | --- |
| Overview | Overview | Server health, GPU memory and temperature, active models, requests, recent jobs. Put raw capability and persistence values behind Diagnostics. |
| Models | Models → Library, Discover, Downloads | Show installed models first for returning users. Open Discover for an empty library. Keep a queue count visible outside Downloads. |
| Presets | Models → select a model → Presets | Start with the current settings. Preview changes, validate and show the YAML diff before applying. Keep raw YAML under Advanced. |
| Benchmarks | Models → select a model → Benchmarks | Link to comparisons from the library. Warn about affected users and GPUs before a run. |
| Playground | Playground | Carry the selected model through from Library. Show available models, the active identity and model status before asking for a prompt. |
| Harnesses | Playground → Tools for use. Settings → Integrations for installation | Separate running a configured tool from trusting its source and managing its service. |
| Connect an app | Settings → API keys | Show owner, scope, last use and expiry. Reveal secrets once. Revoke from the named row. State clearly when keys expire at restart. |
| Plugins | Settings → Integrations | Installation, trust, compatibility and enablement. Link directly from a blocked model. |
| Updates & restore | Settings → System → Updates | Show current and candidate versions, compatibility, expected interruption and rollback readiness. |
| Restore points and Backups | Settings → System → Recovery | Distinguish reverting an installation from restoring user data. Pick a named point or upload an archive. Inspect and confirm before import or restore. |
| Missing administration | Settings → Access → Users & roles, Audit log | List people, effective access and active sessions. Allow admins to review role changes and scoped grants. |
| Theme and session | Account menu | Appearance, signed-in identity and logout. Keep personal preferences separate from server-wide settings. |

Keep Overview, Models and Playground as primary destinations. Give Settings a labeled gear. A user who can use a harness should never need installation permissions to find it. Link important failures to the precise settings page that fixes them.

## First implementation priorities

### 1. Make search lead to a usable model

Today, search returns a separate text response. The download form asks the person to supply repository, revision, path, expected bytes and checksum. The live Hugging Face adapter is unavailable. Until it is connected, show an unavailable state and keep the local library accessible.

- Search by name, publisher or repository ID. Keep the query, filters, selected row and scroll position when switching files or returning from details.
- Compare task, format, licence, file size, access restrictions and fit at a glance. Offer a fit filter only when hardware data is available. Unknown hardware and insufficient memory are different outcomes.
- Select a file and quantization. Show disk space, estimated VRAM at the chosen context, supported architecture and required plugins. Treat memory fit as an estimate. Show the reason for any blocked action and a route to resolve it.
- Resolve the exact revision, checksum and size from trusted metadata. Put them in a read-only disclosure. Never invent missing checksums. Offer scoped token selection for gated files.
- Queue without leaving the results. Show progress, pause, resume, verification and failures. Open the verified model in Library with Load, Presets, Benchmark and Playground actions. Avoid duplicate jobs.
- Distinguish no matches, service unavailable, restricted access, missing metadata, insufficient disk and checksum failure. Preserve work on retry.

### 2. Make access understandable

The auth runtime supports roles and grants. The current web and CLI surfaces lack account management. The current grant system adds access. A model-specific grant cannot restrict a permission already inherited from a role. Show inherited and extra access separately. For example, a Viewer with a scoped UseModels grant can use that model while retaining broader read access. Show the effective result before saving. Keep authorization on the server and preserve the last active admin. Password resets, sessions and audit review need their own authorized operations.

### 3. Remove avoidable admin work

Use a named record and its actions instead of asking people to copy IDs, hashes or Base64. Replace raw enum names and implementation notes with plain descriptions and next actions. Keep technical details available for troubleshooting. Treat unavailable features as visible capabilities with explanations where relevant. Show a confirmation with impact and recovery options before destructive operations.

## Acceptance checks

- From an empty library, find a compatible file, inspect its licence and queue it without typing metadata. Reload the page and find the same job.
- From the library, load a model and open chat without copying the model ID. Preserve a typed prompt when the engine is unavailable.
- A viewer can browse allowed resources without encountering admin forms. An admin can find a person, preview their effective model access and undo an extra grant.
- On a narrow screen, open model details as a full-width step with Back to results. Keep controls keyboard accessible, restore focus on return and announce queue changes. Check light and dark themes, 200% zoom and status labels without colour.
- Test an offline engine, missing telemetry, rejected model licence, interrupted transfer and invalid restore archive alongside successful workflows.

## Review references

- [Web shell, navigation and forms](../../packages/web/runtime/src/view.blood)
- [Route and mutation handlers](../../packages/web/runtime/src/runtime.blood)
- [Built-in permissions](../../packages/auth/api/v1/src/auth_api.blood) and [grant resolution](../../packages/auth/runtime/src/state.blood)
- [Original design direction](../DESIGN.md) and [requirements](../BRIEF.md)

## Model monitor and server workspaces

These are design requirements for review. Neither preview connects to a running server.

### Model monitor

Open from a loaded model in Overview, Library or Playground. Keep model allocation, device totals and live computation distinct. Show VRAM per GPU, system RAM, disk-only weights, CPU work, disk throughput and generation rate. List KV caches, scratch buffers, mapped files and shared allocations separately where measured. Avoid double-counting an on-disk copy of resident weights. Distinguish host-wide counters from model-specific ones. Show the source and age of every sample.

For MoE models, offer a layer selector, a placement grid and routed-expert counts over time. Pin an expert to inspect where its weights reside, transfers, execution device and recent selection frequency. Do not infer routing or expert placement from GPU utilization. Show unavailable where the engine cannot report a value. Hide expert controls for dense models. Pausing freezes the display only.

### Settings → Workspaces

An administrator names a workspace, chooses or creates a project directory beneath an approved server root, grants individual members read-only or read/write access and selects allowed harnesses. An admin can preview a specific user and harness combination. Never accept an arbitrary host path from a project or a user prompt.

- Starting a session requires an active user, harness permission, explicit workspace membership, an allowed harness and permission for the selected model. A missing grant denies launch. General harness use never implies access to every project.
- Start an isolated environment per session. Expose exactly one approved project directory as `/workspace`, alongside a minimal read-only runtime and private temporary storage. Project commands, plugins, terminals, file APIs, child processes and background jobs must share the boundary. Exclude other workspaces, host paths, service sockets, app data and server credentials. Mediate model access through a scoped gateway connection. Block other network access by default.
- Verify isolation on the host before starting a project. Refuse launch if the boundary cannot be established. Test path resolution, symlinks, nested mounts, read-only enforcement and concurrent sessions across projects on the actual host.
- Recheck permissions at launch and on access changes. Terminate affected processes and invalidate their access when membership is revoked. Keep audit records. Removing a workspace registration must preserve project files by default.

### VRAM and context planning

Show per-GPU and aggregate weights, KV cache, temporary compute buffers, other use and free capacity. Count context in tokens and show its memory cost through the KV cache. Avoid counting the same allocation twice. Track the prompt, generated tokens, context limit and allocation policy. Prefer measured allocation counters and label estimates and unknowns.

Keep planning distinct from live usage. Let operators vary context length, session count and cache precision without changing the running configuration. Flag the first GPU to exceed capacity, even when total fleet memory appears sufficient. Estimates should account for actual cache placement, architecture, precision support, reservations and peak overhead where known.

## Model presets and benchmark comparisons

From Models → Library, choose a model and open Configure. Keep the model identity, revision, active version and draft name visible across configuration, testing and results. Editing a draft must leave the running preset unchanged.

- Show the settings supported by the detected engine, plugin and scheduler. Identify scheduler limits separately from engine YAML. Avoid offering unsupported cache types, tensor splits or draft models. Map GPU labels to stable PCI addresses.
- Recompute per-card weight, KV, buffer and reserve estimates after each edit. Show the first limiting card. Distinguish hardware estimates from measured peaks. Flag a reply limit that leaves no prompt space.
- Compare against an immutable baseline, warn about intervening manual edits, validate configuration and reload compatibility, and show the required interruption before a separate apply action.
- Benchmark the selected model revision with one or more saved configurations. Support quick and full runs, repeats, prefill, decode and concurrency. Keep input, output and concurrency fixed for like-for-like comparisons. Make saturation tests a separate workload.
- Review affected people and cards before reserving them. Drain current requests, prevent new work on reserved cards and serialize load, warmup, measurement and unload. Restore the previous loadout on success, cancellation or failure. Verify restoration and report errors.
- Preserve per-pass results, environment metadata, corpus versions and reports. Flag unpaired runs and small differences. Avoid claiming lower KV precision preserves quality without a separate quality test. Keep estimates, example numbers and actual measurements visibly distinct.
