#!/usr/bin/env bash
set -euo pipefail

require_argon2=0
if [ "${1:-}" = "--require-argon2" ]; then
  require_argon2=1
  shift
fi
if [ "$#" -eq 0 ]; then
  printf 'Usage: %s [--require-argon2] BINARY...\n' "$0" >&2
  exit 2
fi
for tool in readelf ldd; do
  if ! command -v "$tool" >/dev/null 2>&1; then
    printf 'error: required audit tool not found: %s\n' "$tool" >&2
    exit 1
  fi
done

status=0
argon2_seen=0
expected_argon2="${RADYARD_EXPECT_ARGON2:-}"
for binary in "$@"; do
  if [ ! -f "$binary" ] || [ ! -x "$binary" ]; then
    printf 'error: audit target is not an executable file: %s\n' "$binary" >&2
    exit 1
  fi
  printf '\n==> %s\n' "$binary"
  readelf -d "$binary" | grep -E 'NEEDED|RPATH|RUNPATH' || true
  resolution=$(ldd "$binary" 2>&1) || {
    printf '%s\n' "$resolution" >&2
    status=1
  }
  printf '%s\n' "$resolution"
  if grep -q 'not found' <<<"$resolution"; then
    printf 'error: unresolved shared library in %s\n' "$binary" >&2
    status=1
  fi
  if grep -q 'libargon2' <<<"$resolution"; then
    argon2_seen=1
  fi
  if [ -n "$expected_argon2" ] && ! grep -Fq "libargon2.so.1 => $expected_argon2" <<<"$resolution"; then
    printf 'error: expected bundled Argon2 runtime: %s\n' "$expected_argon2" >&2
    status=1
  fi
done

if [ "$require_argon2" -eq 1 ] && [ "$argon2_seen" -eq 0 ]; then
  printf 'error: no binary resolved libargon2; auth runtime audit is incomplete\n' >&2
  status=1
fi
if [ "$status" -eq 0 ]; then
  printf '\nruntime dependency audit: PASS\n'
fi
exit "$status"
