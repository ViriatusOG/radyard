#!/usr/bin/env bash
set -euo pipefail

repo_root=$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)
cd "$repo_root"

for script in \
  install.sh \
  setup.sh \
  .github/scripts/test-setup.sh \
  .github/scripts/audit-runtime.sh \
  .github/scripts/check-production-assets.sh \
  .github/scripts/test-installer.sh; do
  bash -n "$script"
done

for required in \
  .github/workflows/ci.yml; do
  if [ ! -f "$required" ]; then
    printf 'error: missing production validation asset: %s\n' "$required" >&2
    exit 1
  fi
done

# The browser suite runs in ci.yml after a native server build.
for file in .github/browser/package.json .github/browser/package-lock.json \
  .github/browser/playwright.config.js .github/browser/tests/production.spec.js; do
  test -f "$file" || { printf 'error: missing browser asset %s\n' "$file" >&2; exit 1; }
done

# These are target-runtime checks. Node/npm and Docker may be used only by the
# separately scoped development/CI workflows, never by the user installer.
if grep -E '^[[:space:]]*(sudo|docker|node|npm)([[:space:]]|$)' install.sh Makefile; then
  printf 'error: target installer/Makefile contains a sudo, Docker, Node, or npm command\n' >&2
  exit 1
fi
if grep -F 'rm -rf "$data_dir"' install.sh; then
  printf 'error: installer must not recursively delete the data directory\n' >&2
  exit 1
fi

for required_text in \
  '--upgrade' \
  '--bundle-argon2' \
  'test-installer.sh' \
  'audit-runtime.sh'; do
  if ! grep -Fq -e "$required_text" install.sh .github/workflows/ci.yml Makefile; then
    printf 'error: missing production validation contract: %s\n' "$required_text" >&2
    exit 1
  fi
done

printf 'production asset static checks: PASS\n'
