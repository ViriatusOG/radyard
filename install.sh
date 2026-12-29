#!/usr/bin/env bash
set -euo pipefail

usage() {
  cat <<'EOF'
Usage: ./install.sh [OPTIONS]

Install Radyard's preflight, server, and radctl binaries without sudo.

Options:
  --prefix PATH       Installation prefix (default: $HOME/.local)
  --data-dir PATH     Runtime data directory (default: $HOME/.local/share/radyard)
  --blood PATH        Blood 0.0.26 executable (default: $BLOOD or blood on PATH)
  --upgrade           Upgrade an existing installation without deleting data
  --bundle-argon2     Bundle libargon2 and use prefix-relative launchers
  --offline           Skip package fetching; require a populated cache
  -h, --help          Show this help

Environment overrides:
  BLOOD_CC, BLOOD_WASM_LD, BLOOD_CACHE_DIR, BLOOD_DB, BLOOD_PKG_CACHE,
  ARGON2_LIB_DIR, LIBRARY_PATH, LD_LIBRARY_PATH

The first install fetches locked packages unless --offline is supplied.
EOF
}

prefix="$HOME/.local"
data_dir="$HOME/.local/share/radyard"
blood="${BLOOD:-}"
offline=0
upgrade=0
bundle_argon2=0

while [ "$#" -gt 0 ]; do
  case "$1" in
    --prefix)
      [ "$#" -ge 2 ] || { printf 'error: --prefix requires a path\n' >&2; exit 2; }
      prefix=$2
      shift 2
      ;;
    --data-dir)
      [ "$#" -ge 2 ] || { printf 'error: --data-dir requires a path\n' >&2; exit 2; }
      data_dir=$2
      shift 2
      ;;
    --blood)
      [ "$#" -ge 2 ] || { printf 'error: --blood requires a path\n' >&2; exit 2; }
      blood=$2
      shift 2
      ;;
    --upgrade)
      upgrade=1
      shift
      ;;
    --bundle-argon2)
      bundle_argon2=1
      shift
      ;;
    --offline)
      offline=1
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      printf 'error: unknown option: %s\n' "$1" >&2
      usage >&2
      exit 2
      ;;
  esac
done

repo_root=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
cd "$repo_root"

require_tool() {
  if ! command -v "$1" >/dev/null 2>&1; then
    printf 'error: required tool not found: %s\n' "$1" >&2
    printf 'Set BLOOD, BLOOD_CC, or BLOOD_WASM_LD to an absolute executable path.\n' >&2
    exit 1
  fi
}

if [ -z "$blood" ]; then
  blood=$(command -v blood || true)
fi
if [ -z "$blood" ] && [ -x "$repo_root/.research/toolchain/blood-0.0.26/blood" ]; then
  blood="$repo_root/.research/toolchain/blood-0.0.26/blood"
fi
if [ -z "$blood" ]; then
  printf 'error: Blood compiler not found; set BLOOD or use --blood PATH\n' >&2
  exit 1
fi

local_llvm="$repo_root/.research/blood-web-tests/toolchain-local/usr/lib/llvm-22/bin"
if [ -z "${BLOOD_CC:-}" ] && [ -x "$local_llvm/clang" ]; then
  blood_cc="$local_llvm/clang"
else
  blood_cc="${BLOOD_CC:-clang}"
fi
if [ -z "${BLOOD_WASM_LD:-}" ] && [ -x "$local_llvm/wasm-ld" ]; then
  blood_wasm_ld="$local_llvm/wasm-ld"
else
  blood_wasm_ld="${BLOOD_WASM_LD:-wasm-ld}"
fi
require_tool "$blood"
require_tool "$blood_cc"
require_tool "$blood_wasm_ld"
export BLOOD_CC="$blood_cc"
export BLOOD_WASM_LD="$blood_wasm_ld"

case "$prefix" in
  /*) ;;
  *) printf 'error: --prefix must be an absolute path\n' >&2; exit 2 ;;
esac
case "$data_dir" in
  /*) ;;
  *) printf 'error: --data-dir must be an absolute path\n' >&2; exit 2 ;;
esac

if [ "$upgrade" -eq 1 ]; then
  if [ ! -d "$data_dir" ]; then
    printf 'error: --upgrade requires an existing data directory: %s\n' "$data_dir" >&2
    exit 2
  fi
  if [ ! -x "$prefix/bin/radyard-server" ] && [ ! -x "$prefix/lib/radyard/bin/radyard-server" ]; then
    printf 'error: --upgrade requires an existing Radyard installation at %s\n' "$prefix" >&2
    exit 1
  fi
fi

cache_root="${XDG_CACHE_HOME:-$HOME/.cache}/radyard"
export BLOOD_CACHE_DIR="${BLOOD_CACHE_DIR:-$cache_root/compiler}"
export BLOOD_DB="${BLOOD_DB:-$cache_root/db}"
export BLOOD_PKG_CACHE="${BLOOD_PKG_CACHE:-$cache_root/pkg}"
export BLOOD_TOOLCHAIN_AUTO=0

if [ -z "${ARGON2_LIB_DIR:-}" ] && [ -d "$repo_root/.research/toolchain-local/argon2/usr/lib/x86_64-linux-gnu" ]; then
  ARGON2_LIB_DIR="$repo_root/.research/toolchain-local/argon2/usr/lib/x86_64-linux-gnu"
fi
if [ -n "${ARGON2_LIB_DIR:-}" ]; then
  case ":${LIBRARY_PATH:-}:" in
    *":$ARGON2_LIB_DIR:"*) ;;
    *) export LIBRARY_PATH="$ARGON2_LIB_DIR${LIBRARY_PATH:+:$LIBRARY_PATH}" ;;
  esac
  case ":${LD_LIBRARY_PATH:-}:" in
    *":$ARGON2_LIB_DIR:"*) ;;
    *) export LD_LIBRARY_PATH="$ARGON2_LIB_DIR${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" ;;
  esac
fi

if [ "$bundle_argon2" -eq 1 ]; then
  if [ -z "${ARGON2_LIB_DIR:-}" ]; then
    printf 'error: --bundle-argon2 requires ARGON2_LIB_DIR with libargon2.so.1\n' >&2
    exit 1
  fi
  if [ ! -f "$ARGON2_LIB_DIR/libargon2.so.1" ]; then
    printf 'error: Argon2 runtime not found: %s/libargon2.so.1\n' "$ARGON2_LIB_DIR" >&2
    exit 1
  fi
fi

if [ "$bundle_argon2" -eq 1 ]; then
  runtime_dir="$prefix/lib/radyard"
  install_bin_dir="$runtime_dir/bin"
else
  runtime_dir=""
  install_bin_dir="$prefix/bin"
fi

mkdir -p "$prefix/bin" "$install_bin_dir"
# Only restrict newly created directories. Keep existing permissions during upgrades.
(umask 077 && mkdir -p "$data_dir")
staging=$(mktemp -d "$prefix/.radyard-install.XXXXXX")
cleanup() {
  rm -rf -- "$staging"
}
trap cleanup EXIT
mkdir -p "$staging/bin"
if [ "$bundle_argon2" -eq 1 ]; then
  mkdir -p "$staging/lib"
  cp "$ARGON2_LIB_DIR/libargon2.so.1" "$staging/lib/libargon2.so.1"
fi

if [ "$offline" -eq 0 ]; then
  printf 'Fetching locked Blood packages...\n'
  BLOOD_OFFLINE=0 "$blood" pkg fetch
fi

export BLOOD_OFFLINE=1
printf 'Building Radyard binaries...\n'
"$blood" --db "$BLOOD_DB" build --offline radyard.preflight.main -o "$staging/bin/preflight"
"$blood" --db "$BLOOD_DB" build --offline radyard.server.main -o "$staging/bin/radyard-server"
"$blood" --db "$BLOOD_DB" build --offline radyard.radctl.main -o "$staging/bin/radctl"
chmod 0755 "$staging/bin/preflight" "$staging/bin/radyard-server" "$staging/bin/radctl"

# Build in a staging directory so a failed upgrade leaves the previous binaries
# in place. The data directory is never removed or recreated by the upgrade.
if [ "$bundle_argon2" -eq 1 ]; then
  mkdir -p "$runtime_dir/lib"
  mv -f "$staging/lib/libargon2.so.1" "$runtime_dir/lib/libargon2.so.1"
fi
for binary in preflight radyard-server radctl; do
  mv -f "$staging/bin/$binary" "$install_bin_dir/$binary"
done

write_launcher() {
  name=$1
  launcher="$staging/$name"
  {
    printf '%s\n' '#!/usr/bin/env bash' 'set -e'
    printf '%s\n' 'prefix=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)'
    printf '%s\n' 'export LD_LIBRARY_PATH="$prefix/lib/radyard/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"'
    printf 'exec "$prefix/lib/radyard/bin/%s" "$@"\n' "$name"
  } > "$launcher"
  chmod 0755 "$launcher"
  mv -f "$launcher" "$prefix/bin/$name"
}
if [ "$bundle_argon2" -eq 1 ]; then
  for binary in preflight radyard-server radctl; do
    write_launcher "$binary"
  done
fi

printf '\nInstalled Radyard in %s\n' "$prefix"
printf 'Data directory: %s\n' "$data_dir"
if [ "$upgrade" -eq 1 ]; then
  printf 'Upgrade preserved the existing data directory.\n'
fi
if [ "$bundle_argon2" -eq 1 ]; then
  printf 'Bundled libargon2 runtime: %s\n' "$runtime_dir/lib/libargon2.so.1"
  printf 'Launchers in %s set LD_LIBRARY_PATH automatically.\n' "$prefix/bin"
fi
printf '\nStart the server with:\n'
printf '  umask 077\n  export RADYARD_PREFLIGHT_BIN="%s"\n' "$prefix/bin/preflight"
printf '  export RADYARD_DATA_DIR="%s"\n' "$data_dir"
if [ "$bundle_argon2" -eq 0 ] && [ -n "${ARGON2_LIB_DIR:-}" ]; then
  printf '  export LD_LIBRARY_PATH="%s"\n' "$LD_LIBRARY_PATH"
fi
printf '  "%s"\n' "$prefix/bin/radyard-server"
printf '\nCheck the CLI with:\n  "%s" status\n' "$prefix/bin/radctl"
