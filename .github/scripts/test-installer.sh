#!/usr/bin/env bash
set -euo pipefail

repo_root=$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)
tmp=$(mktemp -d)
cleanup() {
  rm -rf -- "$tmp"
}
trap cleanup EXIT

prefix="$tmp/prefix"
data_dir="$tmp/data"
extra_args=()
bundle=0
if [ "${BUNDLE_ARGON2:-0}" = "1" ]; then
  if [ -z "${ARGON2_LIB_DIR:-}" ]; then
    printf 'error: BUNDLE_ARGON2=1 requires ARGON2_LIB_DIR\n' >&2
    exit 1
  fi
  extra_args+=(--bundle-argon2)
  bundle=1
fi

run_install() {
  "$repo_root/install.sh" --offline --prefix "$prefix" --data-dir "$data_dir" "$@"
}

# The first run starts with no prefix or data directory.
run_install ${extra_args[@]+"${extra_args[@]}"}
if [ "$bundle" -eq 1 ]; then
  binary_dir="$prefix/lib/radyard/bin"
  test -f "$prefix/lib/radyard/libargon2.so.1"
else
  binary_dir="$prefix/bin"
fi
for binary in preflight radyard-server radctl; do
  test -x "$binary_dir/$binary"
done

# An upgrade must preserve both a top-level and a nested data file.
mkdir -p "$data_dir/nested"
printf 'top-level sentinel\n' > "$data_dir/upgrade-sentinel"
printf 'nested sentinel\n' > "$data_dir/nested/upgrade-sentinel"
printf 'top-level sentinel\n' > "$tmp/expected-top"
printf 'nested sentinel\n' > "$tmp/expected-nested"
run_install --upgrade ${extra_args[@]+"${extra_args[@]}"}
cmp "$tmp/expected-top" "$data_dir/upgrade-sentinel"
cmp "$tmp/expected-nested" "$data_dir/nested/upgrade-sentinel"

# A missing data directory is an error, not permission to start over silently.
if output=$("$repo_root/install.sh" --offline --upgrade \
  --prefix "$tmp/missing-prefix" --data-dir "$tmp/missing-data" 2>&1); then
  printf 'error: upgrade unexpectedly succeeded without data\n' >&2
  exit 1
fi
if ! grep -Fq 'requires an existing data directory' <<<"$output"; then
  printf 'error: upgrade failed for an unexpected reason: %s\n' "$output" >&2
  exit 1
fi

if [ "$bundle" -eq 1 ]; then
  grep -Fq 'LD_LIBRARY_PATH="$prefix/lib/radyard/lib' "$prefix/bin/radyard-server"
  env -u LD_LIBRARY_PATH "$prefix/bin/radctl" --simulated status >/dev/null
fi
printf 'installer clean/upgrade checks: PASS (bundle_argon2=%s)\n' "$bundle"
