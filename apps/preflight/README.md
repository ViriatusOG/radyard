# Radyard preflight

`radyard.preflight` is a Blood 0.0.26 executable. It checks the `amdgpu` kernel
module, `/dev/kfd`, DRM render-node names, ROCm version metadata, `CC`/`CXX`
compiler versions, free disk space, and CPU flags. It uses host filesystem,
environment, and subprocess capabilities only; there is no Node, npm, Docker, or
install script.

GPU checks are reported separately from host checks. `PreflightReport.gpu_ok`
is false when any GPU check fails, but `web_start_allowed` remains true unless a
host check fails. The executable prints every result and exits 0 when web
startup is allowed, or 2 when a host check blocks it. A GPU failure therefore
does not prevent the web UI from starting.

The server composition root remains outside this phase's allowed edit scope.
It should call `run_checks()` before serving and use `report.web_start_allowed`
as the startup gate; the pure `build_report` tests document and verify that a
GPU-only failure does not set that gate to false.

ROCm discovery uses `ROCM_PATH` (default `/opt/rocm`) and `.info/version`.
Disk space uses `df -P -B1` on `RADYARD_DATA_DIR` (default `/`) and requires at
least 1 GiB available. CPU checking records SSE4.2, AVX2, and AVX512F flags and
requires at least SSE4.2 or AVX2. These are explicit, configurable Linux host
checks rather than claims about unverified hardware.
