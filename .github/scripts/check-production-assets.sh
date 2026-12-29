#!/usr/bin/env bash
set -euo pipefail

repo_root=$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)
cd "$repo_root"

for script in \
  install.sh \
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

# Browser validation assets are a pending checkpoint: when present they are
# validated, and their absence is reported but not a gate failure.
browser_assets_pending=0
for optional in \
  .github/workflows/browser.yml \
  .github/browser/package.json \
  .github/browser/playwright.config.js \
  .github/browser/tests/production.spec.js; do
  if [ -f "$optional" ]; then
    case "$optional" in
      *.js) node --check "$optional" 2>/dev/null || { printf 'error: invalid JavaScript asset: %s\n' "$optional" >&2; exit 1; } ;;
    esac
  else
    browser_assets_pending=1
  fi
done
if [ "$browser_assets_pending" -eq 1 ]; then
  printf 'note: browser validation assets are pending (not yet committed)\n'
fi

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
