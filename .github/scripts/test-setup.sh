#!/usr/bin/env bash
# Runs setup.sh for real: installs packages and services, then removes them.
# Only for a throwaway Ubuntu machine with sudo, such as a CI runner.
set -euo pipefail
[ "${CI:-}" = true ] || { printf 'error: this changes the machine. Set CI=true on a throwaway one.\n' >&2; exit 2; }

repo_root=$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf -- "${tmp:?}"' EXIT
git clone -q "file://$repo_root" "$tmp/repo"
git -C "$tmp/repo" checkout -q -B setup-test
setup() { sudo RADYARD_SETUP_REPO="file://$tmp/repo" RADYARD_SETUP_BRANCH=setup-test bash -s "$@" < "$repo_root/setup.sh"; }
packages() { dpkg-query -W -f '${Package} ${db:Status-Status}\n' | grep ' installed$' | sort; }
chmod 755 "$tmp"
packages > "$tmp/before"

setup install --no-engine --dir /opt/radyard-test
curl -fsS http://127.0.0.1:18482/health
systemctl is-enabled radyard.service radyard-worker.service
sudo touch /opt/radyard-test/data/sentinel

# Uninstalling keeps the data. Deleting it is a separate choice.
sudo radyard uninstall --yes
sudo test -f /opt/radyard-test/data/sentinel
test ! -e /usr/local/bin/radyard
test ! -e /etc/systemd/system/radyard.service
packages | diff "$tmp/before" -
setup uninstall --delete-data --yes
test ! -e /opt/radyard-test
test ! -e /var/lib/radyard-setup
printf 'setup install/uninstall checks: PASS\n'
