# Linux host integration

Radyard can serve its UI without a host helper. The optional Linux integration uses the same non-root Unix account for Radiance and Radyard. Use a private project root, a dedicated engine and a trusted single-user host. Keep both services on loopback. Local OS users with access to the Radiance HTTP port can issue direct engine requests. Radyard permissions govern access through Radyard.

## Project layout

[`setup.sh`](INSTALL.md#install-on-a-server) creates this layout and the boot services for you. The rest of this section explains how to do it by hand.

Run these examples from the private project root. The supplied `src/tools/run-host` expects the repository in `src`, Radyard binaries in `bin/server` and `bin/preflight`, the matching Radiance binary in `engine/radiance`, and its plugin tree in `engine/radiance_home`. It uses `data`, `workspaces`, `home` and `tmp` alongside them. See [dependencies](DEPENDENCIES.md) for host requirements. The standard app installer does not provision these optional components.

With the matching HIP compiler and Go toolchain on PATH, run the following from a root that already contains the app binaries and source tree.

```sh
umask 077
mkdir -p data workspaces/main tmp home
export TMPDIR="$PWD/tmp" HOME="$PWD/home"
hipcc --offload-arch=gfx1201 src/tools/check-gpus.hip -o bin/check-gpus
bin/check-gpus
CGO_ENABLED=0 go build -trimpath -o bin/workspace-bridge src/tools/workspace-bridge.go
```

Adjust the target for your hardware. Check each PCI ID against the engine’s device order. Write a single line of comma-separated lowercase addresses to `data/pci-order` when overriding DRM order. Repeat the check after changing device visibility. The native probe runs one small HIP kernel per visible GPU and checks every returned value.

## Running the services

Each command runs in the foreground. Use separate terminals or a supervisor. Start each once. The launcher does not configure boot services; `setup.sh` does.

```sh
src/tools/run-host engine
src/tools/run-host worker
src/tools/run-host server
```

The engine command validates `data/radiance.yaml` and pipes stdout and stderr to the log collector. The worker processes queued downloads every five seconds. The web app listens on 127.0.0.1 port 18482. Forward only the app port to the client with `ssh -N -L 18482:127.0.0.1:18482 user@host`. The server command prints a setup code. Enter it on the setup page to create the administrator. Session cookies for the same hostname can collide across ports.

Two more commands run once and exit. They work while the server runs.

```sh
src/tools/run-host reset-password USERNAME
src/tools/run-host restore-backup radyard-backup.json
```

The first prints a new password for an account. The second prepares a file from **Settings → Backup**, and a restart of the server puts it back. [Installation](INSTALL.md#locked-out) explains both.

## Models and activation

Models can queue public RAD and GGUF files with Git LFS size and SHA-256 metadata. Queueing pins the exact revision. A single worker resumes partial transfers, checks free space, verifies length and digest and renames the file into `data/host/models`. Requeue a failed job to retry. Cancelling removes the job and its partial file, and stops a running transfer within a second or so. Deleting a downloaded file is refused while a saved preset names it or `data/radiance.yaml` mentions it. The verified label describes the bytes at publication. It does not establish compatibility, trust in the publisher, or later file integrity. Gated repositories, arbitrary URLs and sharded checkpoint directories are unsupported.

Use **Review and activate** only for a dedicated fleet. The exact line `# radyard-managed-fleet` marks the start of the replaceable section. All memory settings and all models below it are replaced together. Keep server settings above the marker and omit credentials from the managed block. A minimal layout follows.

```yaml
server:
  host: 127.0.0.1
  port: 18481
# radyard-managed-fleet
memory:
  gpu-headroom-mib: 96
models:
  example:
    model: /absolute/path/to/verified.rad
    cards: [0]
    tp: 1
    max-model-len: 8192
    max-num-seqs: 8
```

The helper runs `radiance --check` and `/admin/reload/check` before a managed change. Review shows the diff and binds confirmation to the old and new file digests. Activation saves one previous file, atomically replaces the managed file, calls reload and checks health. A named, required cold model is loaded before rechecking. Each model load may take up to 30 minutes. Optional on-demand models may remain cold until a request. If reload or health fails, the helper restores the file and retries reload. Check engine state manually after any failure. Do not edit the file concurrently. The backup is not a crash recovery journal.

In **Benchmarks**, select saved single-instance configurations to switch between tests. The key must allow every selected preset name. The last activated configuration stays in place even if a later benchmark fails. Pausing or closing the browser does not undo activation. Run comparisons on an idle server. Export before leaving the page.

## Gated Hugging Face models

Open the model card on Hugging Face, sign in, and request access. Once approved, create a fine-grained read token scoped to the model. Save the token on the server as `data/host/hf-token`, owned by the Radyard service account with mode `600` or `400`. Keep the token out of the repository and browser. The web server and download worker read the file when needed.

In Radyard, paste the exact Hugging Face repository ID or URL. The model card and revision-specific files link to the author's configuration examples. Radyard administrators can queue gated RAD and GGUF files using the server token. Downloaded files enter the shared server library, so review the model terms before adding a gated model to a shared server.

## Versions and hardware

Open **Settings → Versions and hardware** for the server’s software and hardware. **Check for updates** checks the Radiance stable releases and the harness upstreams. The selected harness versions remain pinned by their adapters. Linux packages and driver updates are managed by the host distribution. For project-local builds, record the Git commit used to build the deployed server in `bin/server.revision` alongside the binary to show the deployed build in the inventory.

## Workspaces and harnesses

Under **Settings → Users**, assign an existing absolute directory directly under `workspaces`, such as `/path/to/root/workspaces/main`. Keep the parent private and controlled by the administrator. Provision a clean directory per account. Do not place bind mounts, hard links to private files or service sockets in a workspace. Assigning the same path to two users shares the files.

Install the versioned adapters from **Settings → Harnesses**. microPi uses a pinned static release. DeepSeek uses the separate pinned Node distribution and lockfile, with lifecycle scripts disabled. Each one-shot job checks user permissions for the selected model and obtains the user’s workspace from the account store. Bubblewrap creates private namespaces and a temporary home. The only writable project mount is the assigned directory at `/workspace`. CLI binaries and required libraries are read-only. The adapter bridge permits text chat for one model over a private socket. It does not expose the host network, a shell service, other workspaces or Radyard’s credential store. Tasks may edit files inside the workspace. Keep secrets out of tasks and workspaces. Task text currently passes through local process arguments. The integration is intended for a trusted host and has no per-user cgroup quotas.

To run a task, open **Settings → Harnesses**, choose DeepSeek Harness or microPi, select a model your account can use, and enter the task. If the card shows **Assign my workspace**, follow that link to your account, save the project directory, and return to Harnesses. The same folder assignment applies to both harnesses.

A different harness requires a versioned Radyard adapter that installs a pinned artifact, invokes its task interface through the isolated workspace bridge, and restricts model access to the selected model. The advanced plugin controls apply to registered adapters.

By default the bridge calls loopback Radiance. An operator can instead configure a compatible loopback `RADYARD_HARNESS_URL` with `RADYARD_HARNESS_KEY`. This path does not meter usage against Radyard’s Playground keys. Long-running web sessions, extension lifecycle, automatic harness updates and full restore remain separate work.

## Validation

Run `src/tools/test-host` for offline transfer and rollback fixtures. To exercise the real isolated binaries with a test inference service, use the following from the project root.

```sh
export TMPDIR="$PWD/tmp" HOME="$PWD/home" RADYARD_DATA_DIR="$PWD/data"
export RADYARD_WORKSPACE_BRIDGE="$PWD/bin/workspace-bridge"
export TEST_UPI="$PWD/data/host/harnesses/micro-pi/upi-v0.5.23/upi" TEST_DSH=1
CGO_ENABLED=0 go test -count=1 src/tools/workspace-bridge.go src/tools/workspace-bridge_test.go
```
