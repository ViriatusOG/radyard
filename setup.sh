#!/usr/bin/env bash
# Installs and removes Radyard with everything it needs on an Ubuntu server.
#
#   curl -fsSL https://raw.githubusercontent.com/ViriatusOG/radyard/next/setup.sh | sudo bash
#   sudo radyard uninstall
#
# It reuses what the server has, installs only what is missing, and writes down
# what it added in /var/lib/radyard-setup, so that uninstall removes just that.
# It never installs, upgrades or removes ROCm.
set -euo pipefail
export LC_ALL=C
umask 022

repo=${RADYARD_SETUP_REPO:-https://github.com/ViriatusOG/radyard.git}
branch=${RADYARD_SETUP_BRANCH:-next}
raw_url=https://raw.githubusercontent.com/ViriatusOG/radyard/next/setup.sh
blood_version=0.0.26
blood_sha256=48d8559540831112ae35d5699db990eec5176566eee8e3ac29505fd34e62c1e6
blood_url="https://github.com/anomalyco/blood/releases/download/v$blood_version/blood-$blood_version-linux-x86_64.tar.gz"
engine_repo=${RADYARD_SETUP_ENGINE_REPO:-https://git.stilldeadco.de/radiance/radiance-ro.git}
engine_version=2.14.0
engine_commit=${RADYARD_SETUP_ENGINE_COMMIT:-9de96b5faed138c869a36611e8f269d229454c4c}

state=/var/lib/radyard-setup
command_path=/usr/local/bin/radyard
units=(radyard.service radyard-worker.service radyard-engine.service)
meta=radyard-dependencies
marker=.radyard-setup

say() { printf '%s\n' "$*"; }
step() { printf '\n==> %s\n' "$*"; }
note() { printf '    %s\n' "$*"; }
die() { printf '\nerror: %s\n' "$1" >&2; shift; for line in "$@"; do printf '       %s\n' "$line" >&2; done; exit 1; }

usage() {
  cat <<EOF
Usage: setup.sh [install] [OPTIONS]      Install Radyard, or update it
       setup.sh uninstall [OPTIONS]      Remove what the installer added

Install options:
  --check           Show what is there and what would be installed, then stop
  --dir PATH        Where Radyard goes (default: ~/radyard, or /opt/radyard for root)
  --data PATH       Use this existing Radyard data directory
  --fresh           Ignore Radyard data found on this server and start empty
  --no-engine       Do not set up Radiance
  --build-engine    Build a separate Radiance even if one is running already
  --engine-url URL  Use the Radiance server that runs at this local address

Uninstall options:
  --delete-data     Also delete accounts, presets, API keys and downloaded models
  --yes             Do not ask questions

After installing: radyard {status|code|logs|restart|reset-password NAME|restore-backup FILE|uninstall}
EOF
}

# ---------- small helpers ----------

have() { command -v "$1" >/dev/null 2>&1; }
installed() { [[ $(dpkg-query -W -f '${db:Status-Status}' "$1" 2>/dev/null) == installed ]]; }
at_least() { [[ $(printf '%s\n%s\n' "$2" "$1" | sort -V | head -1) == "$2" ]]; }
recall() { cat "$state/$1" 2>/dev/null || :; }
remember() { printf '%s\n' "$2" > "$state/$1"; }
terminal() { [[ $yes -eq 0 ]] && { : < /dev/tty; } 2>/dev/null; }
# Questions go to the terminal, because the script itself may arrive on stdin.
ask() { local answer; printf '\n%s ' "$1" > /dev/tty; IFS= read -r answer < /dev/tty || answer=; printf '%s' "$answer"; }

# Builds, downloads and file changes in the Radyard folder run as its own account, never as root.
as_owner() {
  local pass=() name
  for name in http_proxy https_proxy no_proxy HTTP_PROXY HTTPS_PROXY NO_PROXY; do
    [[ -z ${!name:-} ]] || pass+=("$name=${!name}")
  done
  (cd / && exec runuser -u "$owner" -- env -i HOME="$owner_home" USER="$owner" LC_ALL=C \
    PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin "${pass[@]}" "$@") < /dev/null
}

# Runs a long step quietly. Its output goes to the log and is shown only if it fails.
logged() {
  local title=$1 started=$SECONDS
  shift
  note "$title"
  if ! "$@" >> "$log" 2>&1; then
    printf '\n--- last lines of %s ---\n' "$log" >&2
    tail -25 "$log" >&2
    return 1
  fi
  (( SECONDS - started < 20 )) || note "  done in $(( (SECONDS - started) / 60 )) min $(( (SECONDS - started) % 60 )) s"
}

port_free() { ! ss -Hltn "sport = :$1" | grep -q .; }
pick_port() {
  local port=$1
  until port_free "$port"; do port=$((port + 10)); done
  printf '%s' "$port"
}

# ---------- looking at the machine ----------

check_machine() {
  [[ $(uname -sm) == 'Linux x86_64' ]] || die 'Radyard needs a 64-bit Intel or AMD Linux server.'
  have apt-get && have systemctl && [[ -d /run/systemd/system ]] || die 'This installer needs Ubuntu with apt and systemd.'
  local id version
  id=$(. /etc/os-release && printf '%s' "${ID:-}")
  version=$(. /etc/os-release && printf '%s' "${VERSION_ID:-}")
  [[ $id == ubuntu ]] && at_least "$version" 24.04 || die "This installer supports Ubuntu 24.04 and newer. This is $id $version."
  grep -Eqm1 '^flags.*(sse4_2|avx2)' /proc/cpuinfo || die 'This processor lacks SSE4.2, which Radyard needs.'
  say "Ubuntu $version"
}

# Sets rocm, rocm_version and rocm_cc. Finds AMD's packages and Ubuntu's own.
find_rocm() {
  rocm='' rocm_version='' rocm_cc=''
  local path
  for path in "${ROCM_PATH:-}" /opt/rocm $(ls -d /opt/rocm-* 2>/dev/null | sort -rV); do
    if [[ -n $path && -d $path && ( -x $path/bin/hipconfig || -f $path/.info/version ) ]]; then rocm=$path; break; fi
  done
  if [[ -z $rocm ]] && have hipconfig; then rocm=$(hipconfig --rocmpath 2>/dev/null || :); fi
  [[ -n $rocm ]] || return 0
  rocm_version=$(head -n 1 "$rocm/.info/version" 2>/dev/null || :)
  [[ -n $rocm_version ]] || rocm_version=$({ "$rocm/bin/hipconfig" --version || hipconfig --version; } 2>/dev/null | head -n 1 || :)
  for path in "$rocm/llvm/bin/clang++" "$rocm/lib/llvm/bin/clang++" "$({ "$rocm/bin/hipconfig" --hipclangpath || hipconfig --hipclangpath; } 2>/dev/null | head -n 1 || :)/clang++"; do
    if [[ -x $path ]]; then rocm_cc=$path; break; fi
  done
}

rocm_can_build() {
  [[ -n $rocm ]] || return 1
  local path
  for path in "$rocm" /usr; do
    if compgen -G "$path/lib/cmake/hip/hip-config.cmake" >/dev/null || compgen -G "$path/lib/*/cmake/hip/hip-config.cmake" >/dev/null; then return 0; fi
  done
  return 1
}

# A compiler counts only if it can really do the job, so each one compiles a small file.
# ROCm's own clang usually lacks WebAssembly, and then it can't build the web app.
find_clang() {
  clang='' wasm_ld='' clang_major=''
  local dir major test_dir
  test_dir=$(mktemp -d)
  printf 'int answer(void){return 42;}\n' > "$test_dir/a.c"
  for dir in "$(dirname "$(command -v clang 2>/dev/null || echo /none/clang)")" $(ls -d /usr/lib/llvm-*/bin 2>/dev/null | sort -rV) "${rocm:-/none}/llvm/bin"; do
    [[ -x $dir/clang ]] || continue
    major=$("$dir/clang" -dumpversion 2>/dev/null | cut -d. -f1) || continue
    [[ $major =~ ^[0-9]+$ ]] && (( major >= 16 )) || continue
    "$dir/clang" --target=wasm32 -c "$test_dir/a.c" -o "$test_dir/a.o" 2>/dev/null || continue
    [[ -n $clang ]] || { clang=$dir/clang clang_major=$major; }
    [[ -x $dir/wasm-ld ]] || continue
    if "$dir/wasm-ld" --no-entry "$test_dir/a.o" -o "$test_dir/a.wasm" 2>/dev/null; then
      clang=$dir/clang wasm_ld=$dir/wasm-ld clang_major=$major
      break
    fi
  done
  rm -rf -- "${test_dir:?}"
}

has_argon2() {
  [[ -f /usr/include/argon2.h ]] && compgen -G '/usr/lib/*/libargon2.so' >/dev/null
}
go_version() { go env GOVERSION 2>/dev/null | sed 's/^go//' || :; }
cmake_version() { cmake --version 2>/dev/null | sed -n '1s/[^0-9]*//p' || :; }

# Fills "missing" with packages, and prints one line for every requirement.
check_dependencies() {
  missing=()
  local item tool package
  need() { note "$(printf '%-24s missing, will install %s' "$1" "$2")"; missing+=("$2"); }
  found() { note "$(printf '%-24s found %s' "$1" "$2")"; }

  if [[ -n $rocm ]]; then found ROCm "$rocm_version at $rocm (it stays as it is)"; else note "$(printf '%-24s not found' ROCm)"; fi
  for item in curl:curl git:git jq:jq flock:util-linux awk:mawk sed:sed diff:diffutils tar:tar xz:xz-utils ss:iproute2; do
    tool=${item%%:*} package=${item#*:}
    if have "$tool"; then found "$tool" "$(command -v "$tool")"; else need "$tool" "$package"; fi
  done
  if [[ -f /etc/ssl/certs/ca-certificates.crt ]]; then found certificates ca-certificates; else need certificates ca-certificates; fi
  # The workspace helper starts bubblewrap at this exact path.
  if [[ -x /usr/bin/bwrap ]]; then found bubblewrap /usr/bin/bwrap; else need bubblewrap bubblewrap; fi
  find_clang
  if [[ -n $clang ]]; then found 'clang 16+' "$clang ($clang_major)"; else need 'clang 16+' clang; fi
  if [[ -n $wasm_ld ]]; then found wasm-ld "$wasm_ld"
  elif [[ -n $clang ]] && apt-cache show "lld-$clang_major" >/dev/null 2>&1; then need wasm-ld "lld-$clang_major"
  else need wasm-ld lld; fi
  if has_argon2; then found libargon2 /usr/include/argon2.h; else need libargon2 libargon2-dev; fi
  if at_least "$(go_version)" 1.22; then found 'Go 1.22+' "$(command -v go) ($(go_version))"; else need 'Go 1.22+' golang-go; fi
  if [[ $engine_mode == build ]]; then
    if at_least "$(cmake_version)" 3.25; then found 'CMake 3.25+' "$(command -v cmake) ($(cmake_version))"; else need 'CMake 3.25+' cmake; fi
    if have ninja; then found Ninja "$(command -v ninja)"; else need Ninja ninja-build; fi
    if have g++; then found 'C++ compiler' "$(command -v g++)"; else need 'C++ compiler' g++; fi
  fi
}

# ---------- packages ----------

rocm_package='^(rocm|roc[a-z]|hip|hsa|amdgpu|amd-smi|comgr|libamdhip|libhsa|libamd-comgr|librocm|libroc|libhip|miopen|migraphx)'

# The missing packages become the dependencies of one small empty package. apt then knows why
# they are here: "apt autoremove" leaves them alone while Radyard is installed, and a package
# that something else needs, or that you install yourself later, stays when Radyard goes.
install_packages() {
  (( ${#missing[@]} )) || { note 'Nothing to install.'; return; }
  local work plan added upgraded wanted
  work=$(mktemp -d)
  chmod 755 "$work"
  wanted=$({ recall wanted-packages; printf '%s\n' "${missing[@]}"; } | sed '/^$/d' | sort -u)
  mkdir -p "$work/p/DEBIAN"
  chmod 755 "$work/p" "$work/p/DEBIAN"
  cat > "$work/p/DEBIAN/control" <<EOF
Package: $meta
Version: $(date -u +%Y%m%d.%H%M%S)
Architecture: all
Maintainer: Radyard installer <root@localhost>
Depends: $(paste -sd, <<< "$wanted" | sed 's/,/, /g')
Description: Packages that the Radyard installer added
 Removed by "radyard uninstall".
EOF
  dpkg-deb --root-owner-group --build "$work/p" "$work/$meta.deb" >> "$log"
  plan=$(apt-get -s install --no-install-recommends "$work/$meta.deb" 2>&1) || {
    printf '%s\n' "$plan" | tail -15 >&2
    die 'Ubuntu cannot install the missing packages. Nothing was changed.'
  }
  if grep -Eq '^(Remv|Purg) ' <<< "$plan"; then
    grep -E '^(Remv|Purg) ' <<< "$plan" >&2
    die 'Installing the missing packages would remove the ones above. Nothing was changed.'
  fi
  if awk '$1=="Inst"{print $2}' <<< "$plan" | grep -Eq "$rocm_package"; then
    awk '$1=="Inst"{print $2}' <<< "$plan" | grep -E "$rocm_package" >&2
    die 'Installing the missing packages would change ROCm. Nothing was changed.'
  fi
  # "Inst name [old version] (new ..." is an upgrade. Only new packages count as added.
  added=$(awk -v meta="$meta" '$1=="Inst" && $3 !~ /^\[/ && $2 != meta {print $2}' <<< "$plan")
  upgraded=$(awk '$1=="Inst" && $3 ~ /^\[/ {print $2}' <<< "$plan" | paste -sd' ')
  # Written before installing, so an interrupted install can still be undone.
  printf '%s\n' "$wanted" > "$state/wanted-packages"
  { recall added-packages; printf '%s\n' "$added"; } | sed '/^$/d' | sort -u > "$state/added-packages.new"
  mv "$state/added-packages.new" "$state/added-packages"
  note "Adding $(sed '/^$/d' <<< "$added" | wc -l) packages, including what they need themselves."
  [[ -z $upgraded ]] || note "They need the current Ubuntu version of these, which will be updated: $upgraded"
  logged 'Downloading and installing...' env DEBIAN_FRONTEND=noninteractive NEEDRESTART_MODE=l \
    apt-get install -y --no-install-recommends -o Dpkg::Use-Pty=0 "$work/$meta.deb" < /dev/null ||
    die 'Installing packages failed. Run the same command again to carry on, or uninstall to undo it.'
  rm -rf -- "${work:?}"
}

# apt says "Purg" for a purge and "Remv" for a plain removal.
removals() { apt-get -s "$@" 2>/dev/null | awk '$1=="Remv" || $1=="Purg" {print $2}' | sort -u; }

remove_packages() {
  installed "$meta" || { rm -f "${state:?}/added-packages" "${state:?}/wanted-packages"; return 0; }
  local before after unneeded=() kept plan
  # What was already unneeded before Radyard goes is none of its business.
  before=$(removals autoremove)
  after=$(removals purge --autoremove "$meta")
  mapfile -t unneeded < <(comm -13 <(printf '%s\n' "$before") <(printf '%s\n' "$after") | comm -12 - <(sort -u "$state/added-packages") | grep -Ev "$rocm_package" || :)
  kept=$(while read -r package; do installed "$package" && printf '%s\n' "$package" || :; done < "$state/added-packages" |
    sort -u | comm -23 - <(printf '%s\n' "${unneeded[@]}" | sort -u) | paste -sd' ')
  # Check the exact command once more. It may remove these packages and nothing else.
  plan=$(removals purge "$meta" "${unneeded[@]}")
  grep -qx "$meta" <<< "$plan" || die 'apt gave an unexpected answer, so no packages were removed.'
  if [[ -n $(comm -23 <(printf '%s\n' "$plan") <(printf '%s\n' "$meta" "${unneeded[@]}" | sort -u)) ]]; then
    note 'Other software needs some of the added packages, so they all stay.'
    unneeded=()
  fi
  logged "Removing ${#unneeded[@]} packages that nothing else needs..." env DEBIAN_FRONTEND=noninteractive NEEDRESTART_MODE=l \
    apt-get purge -y -o Dpkg::Use-Pty=0 "$meta" "${unneeded[@]}" < /dev/null || die 'apt could not remove the packages. See the lines above.'
  [[ -z $kept ]] || note "Kept, because you or other software use them now: $kept"
  rm -f "${state:?}/added-packages" "${state:?}/wanted-packages"
}

# ---------- Radyard that is already here ----------

# Lists data directories with accounts, one per line.
find_data() {
  local home=$1 path
  {
    for path in "$home/.local/share/radyard" /var/lib/radyard; do
      [[ ! -f $path/accounts.json ]] || printf '%s\n' "$path"
    done
    { find "$home" /opt /srv -xdev -maxdepth 6 -path '*/src/tools/run-host' -not -path "$root/*" 2>/dev/null || :; } | while read -r path; do
      path=${path%/src/tools/run-host}/data
      [[ ! -f $path/accounts.json ]] || printf '%s\n' "$path"
    done
  } | sort -u
}

# A Radyard that someone started by hand. Services from this installer don't count.
running_by_hand() {
  local pid
  for pid in $(pgrep -x 'server|radyard-server|radiance' || :) $(pgrep -f 'bash [^ ]*tools/run-host' || :); do
    ! grep -q 'radyard[a-z-]*\.service' "/proc/$pid/cgroup" 2>/dev/null || continue
    if tr '\0' '\n' < "/proc/$pid/cmdline" 2>/dev/null | grep -q 'tools/run-host$' ||
      tr '\0' '\n' < "/proc/$pid/environ" 2>/dev/null | grep -q '^RADYARD_DATA_DIR='; then printf '%s\n' "$pid"; fi
  done
}

choose_place() {
  root=$(recall root)
  if [[ -n $root ]]; then
    [[ -z $dir || $dir == "$root" ]] || die "Radyard is already installed in $root. Uninstall it before you choose another folder."
    owner=$(recall owner) data=$(recall data)
  else
    local login=${SUDO_USER:-root} home
    [[ $login != root ]] || login=''
    home=$(getent passwd "${login:-root}" | cut -d: -f6)
    owner=$login root=${dir:-${login:+$home/radyard}}
    root=${root:-/opt/radyard}
    [[ $root == /* && $root != / && $root != *[[:space:]]* ]] || die '--dir needs a full path without spaces.'
    root=$(realpath -m "$root")
    if [[ -z $data && $fresh -eq 0 ]]; then
      local all=()
      mapfile -t all < <(find_data "$home")
      if (( ${#all[@]} > 1 )); then
        die 'There is more than one Radyard data folder on this server:' "${all[@]}" \
          'Run the command again with --data and the one to keep using, or with --fresh to start empty.'
      fi
      data=${all[0]:-}
    fi
    if [[ -n $data ]]; then
      [[ $data == /* && -f $data/accounts.json ]] || die "There is no Radyard data in $data."
      data=$(realpath "$data")
      owner=$(stat -c %U "$data")
    fi
    if [[ -e $root && -n $(ls -A "$root" 2>/dev/null) && ! -f $root/$marker ]]; then
      die "$root already exists and this installer did not create it." 'Choose another folder with --dir.'
    fi
    if [[ -z $data && -n $(ls -A "$root/data" 2>/dev/null) ]]; then owner=$(stat -c %U "$root/data"); fi
  fi
  owner=${owner:-radyard}
  owner_home=$root/home
}

# Decides between building Radiance, using one that runs, and doing without.
choose_engine() {
  engine_mode=$(recall engine-mode)
  if [[ $no_engine -eq 1 ]]; then engine_mode=none; return; fi
  if [[ -n $engine_url ]]; then
    [[ $engine_url =~ ^http://(127\.0\.0\.1|localhost):[0-9]+$ ]] || die '--engine-url must look like http://127.0.0.1:8000'
    engine_mode=connect
    return
  fi
  if [[ $build_engine -eq 1 ]]; then
    rocm_can_build || die 'Building Radiance needs ROCm with its developer files (hip-dev). This installer never installs ROCm.'
    engine_mode=build
    return
  fi
  if [[ $engine_mode == build || $engine_mode == existing ]]; then return; fi
  if [[ $engine_mode == connect ]]; then engine_url=$(recall engine-url); return; fi
  # The engine that belongs to the Radyard found on this server.
  if [[ -n $data && -x ${data%/data}/engine/radiance ]]; then
    engine_mode=existing engine_dir=${data%/data}/engine
    return
  fi
  local pid port
  for pid in $(pgrep -x radiance || :); do
    port=$(ss -Hltnp | grep "pid=$pid," | awk '{print $4}' | sed 's/.*://' | head -1 || :)
    engine_mode=connect
    [[ -z $port ]] || engine_url=http://127.0.0.1:$port
    break
  done
  if [[ $engine_mode == connect ]]; then
    if [[ -z $engine_url ]]; then
      for port in 8000 18481; do
        if curl -q -s --noproxy '*' --max-time 3 "http://127.0.0.1:$port/health" 2>/dev/null | grep -q '"status"'; then engine_url=http://127.0.0.1:$port; break; fi
      done
    fi
    [[ -n $engine_url ]] || die 'Radiance is running, but its address is unclear.' \
      'Run the command again with --engine-url http://127.0.0.1:PORT, or with --no-engine.'
    return
  fi
  if rocm_can_build; then engine_mode=build; else engine_mode=none; fi
}

describe_plan() {
  step 'What this will do'
  note "Folder:    $root"
  note "Runs as:   the account $owner"
  if [[ -n $data && $data != "$root/data" ]]; then note "Data:      $data (already there, stays where it is)"; else note "Data:      $root/data"; fi
  case $engine_mode in
    build) note "Radiance:  build version $engine_version for the GPUs in this server" ;;
    existing) note "Radiance:  use the one in ${engine_dir:-$(recall engine-dir)}" ;;
    connect)
      note "Radiance:  use the one running at $engine_url. It is not changed or restarted."
      note '           Chat and monitoring work. Loading presets from Radyard does not, because that'
      note '           replaces the whole model setup of the engine. For that, install with --build-engine.' ;;
    none)
      note 'Radiance:  not set up'
      if [[ $no_engine -eq 0 ]]; then
        if [[ -z $rocm ]]; then note '           ROCm was not found, and this installer never installs it.'
        else note "           ROCm $rocm_version is here without its developer files (hip-dev), which building needs."; fi
      fi ;;
  esac
}

# ---------- installing ----------

make_place() {
  if ! getent passwd "$owner" >/dev/null; then
    useradd --system --user-group --home-dir "$root/home" --no-create-home --shell /usr/sbin/nologin "$owner"
    remember created-account "$owner"
    note "Created the account $owner."
  fi
  if [[ ! -d $root ]]; then
    install -d -m 700 -o "$owner" -g "$(id -gn "$owner")" "$root"
  fi
  remember root "$root"
  remember owner "$owner"
  as_owner touch "$root/$marker"
  as_owner mkdir -p "$root/bin" "$root/home" "$root/tmp" "$root/toolchain" "$root/engine"
  if [[ -z $data ]]; then data=$root/data; fi
  workspaces=$root/workspaces
  if [[ $data != "$root/data" && -d ${data%/data}/workspaces && $data == */data ]]; then workspaces=${data%/data}/workspaces; fi
  as_owner bash -c 'umask 077; mkdir -p "$1" "$2"' _ "$data" "$workspaces"
  remember data "$data"
  remember workspaces "$workspaces"
}

fetch_source() {
  local revision
  revision=$(as_owner git ls-remote "$repo" "refs/heads/$branch" | cut -f1) || :
  [[ $revision =~ ^[0-9a-f]{40}$ ]] || die "Cannot reach $repo. Check the internet connection and run the command again."
  latest=$revision
  if [[ $(cat "$root/bin/server.revision" 2>/dev/null) == "$revision" && -x $root/app/bin/radyard-server ]]; then return 1; fi
  as_owner rm -rf "${root:?}/src.new"
  logged 'Downloading Radyard...' as_owner git clone -q --depth 1 --branch "$branch" "$repo" "$root/src.new" || die 'The download failed.'
  latest=$(as_owner git -C "$root/src.new" rev-parse HEAD)
}

fetch_blood() {
  blood=$root/toolchain/blood-$blood_version/blood
  [[ ! -x $blood ]] || return 0
  local existing
  existing=$(command -v blood || :)
  if [[ -n $existing ]] && as_owner "$existing" --version 2>/dev/null | grep -Fqw "$blood_version"; then
    note "Using $existing"
    blood=$existing
    return
  fi
  logged "Downloading the Blood $blood_version compiler..." as_owner bash -c '
    set -euo pipefail
    cd "$1"
    rm -rf new && mkdir new
    curl -q -fsSL --proto "=https" --retry 3 --max-time 600 "$2" -o new.tar.gz
    echo "$3  new.tar.gz" | sha256sum -c -
    tar -xzf new.tar.gz -C new
    rm new.tar.gz
    mv -T new "$4"' _ "$root/toolchain" "$blood_url" "$blood_sha256" "blood-$blood_version" || die 'The compiler could not be downloaded.'
}

build_radyard() {
  local go_bin
  go_bin=$(command -v go)
  logged 'Building Radyard. This takes a few minutes...' as_owner env BLOOD_CC="$clang" BLOOD_WASM_LD="$wasm_ld" XDG_CACHE_HOME="$root/home/.cache" \
    TMPDIR="$root/tmp" bash "$root/src.new/install.sh" --prefix "$root/app" --data-dir "$data" --blood "$blood" || die 'Building Radyard failed. The version that was running, if any, still works.'
  logged 'Building the workspace helper...' as_owner env CGO_ENABLED=0 GOTOOLCHAIN=local TMPDIR="$root/tmp" \
    "$go_bin" build -trimpath -o "$root/bin/workspace-bridge.new" "$root/src.new/tools/workspace-bridge.go" || die 'Building the workspace helper failed.'
  as_owner bash -c '
    set -e
    cd "$1"
    mv -f bin/workspace-bridge.new bin/workspace-bridge
    ln -sfn ../app/bin/radyard-server bin/server
    ln -sfn ../app/bin/preflight bin/preflight
    rm -rf src.old
    if [[ -d src ]]; then mv src src.old; fi
    mv src.new src
    rm -rf src.old
    printf "%s\n" "$2" > bin/server.revision' _ "$root" "$latest"
}

write_settings() {
  web_port=$(recall web-port)
  if [[ -z $web_port ]]; then web_port=$(pick_port 18482); remember web-port "$web_port"; fi
  if [[ $engine_mode == build && -z $engine_url ]]; then
    local port
    port=$(recall engine-port)
    if [[ -z $port ]]; then port=$(pick_port 18481); remember engine-port "$port"; fi
    engine_url=http://127.0.0.1:$port
  elif [[ $engine_mode == existing ]]; then
    local port
    port=$(sed -n '/^server:/,/^[^ ]/s/^ *port: *\([0-9]*\).*/\1/p' "$data/radiance.yaml" 2>/dev/null | head -1)
    engine_url=http://127.0.0.1:${port:-18481}
    engine_dir=${engine_dir:-$(recall engine-dir)}
    remember engine-dir "$engine_dir"
  fi
  remember engine-mode "$engine_mode"
  remember engine-url "$engine_url"
  {
    printf '# Written by setup.sh. Installing again replaces it.\n'
    printf 'data=%q workspaces=%q engine=%q\n' "$data" "$workspaces" "${engine_dir:-$root/engine}"
    printf 'export RADYARD_PORT=%q\n' "$web_port"
    [[ -z $engine_url ]] || printf 'export RADIANCE_URL=%q\n' "$engine_url"
    [[ -z $rocm ]] || printf 'export ROCM_PATH=%q\n' "$rocm"
    printf 'export CC=%q CXX=%q\n' "$clang" "${clang}++"
  } | (cd / && runuser -u "$owner" -- tee "$root/local.conf") > /dev/null
}

write_unit() {
  local name=$1 title=$2 role=$3 extra=$4 groups='' group
  for group in render video; do if getent group "$group" >/dev/null; then groups+="$group "; fi; done
  cat > "/etc/systemd/system/$name" <<EOF
# Written by the Radyard installer. "radyard uninstall" removes it.
[Unit]
Description=$title
After=network-online.target
Wants=network-online.target
StartLimitIntervalSec=600
StartLimitBurst=5

[Service]
User=$owner
SupplementaryGroups=$groups
UMask=0077
ExecStart=$root/src/tools/run-host $role
Restart=always
RestartSec=5
$extra
[Install]
WantedBy=multi-user.target
EOF
}

start_services() {
  write_unit radyard.service 'Radyard web app' server ''
  write_unit radyard-worker.service 'Radyard model downloads' worker ''
  systemctl daemon-reload
  systemctl enable -q radyard.service radyard-worker.service
  systemctl restart radyard.service radyard-worker.service

  for _ in {1..40}; do
    if curl -q -fs --noproxy '*' --max-time 2 "http://127.0.0.1:$web_port/health" >/dev/null; then return; fi
    sleep 0.5
  done
  journalctl -u radyard.service -n 20 --no-pager -o cat >&2 || :
  die 'Radyard was installed but did not start. The lines above say why.'
}

install_command() {
  if [[ -e $command_path && ! -f $state/command ]] && ! grep -q 'radyard-setup' "$command_path" 2>/dev/null; then
    note "$command_path belongs to something else, so the radyard command was not added."
    return
  fi
  install -m 755 "$root/src/setup.sh" "$command_path"
  remember command "$command_path"
}

build_engine() {
  local target=$root/engine/radiance-$engine_version work=$root/engine/build jobs memory home
  if [[ ! -f $target/complete ]]; then
    local free
    free=$(df -Pk "$root" | awk 'END {print $4}')
    (( free > 15728640 )) || { note 'Radiance needs 15 GB of free disk space to build.'; return 1; }
    memory=$(awk '/^MemAvailable:/ {print int($2/2097152)}' /proc/meminfo)
    jobs=$(nproc)
    (( jobs <= memory )) || jobs=$(( memory > 0 ? memory : 1 ))
    logged 'Downloading Radiance...' as_owner bash -c '
      set -euo pipefail
      rm -rf "${1:?}" && git init -q "$1" && cd "$1"
      git fetch -q --depth 1 "$2" "$3" || { git fetch -q "$2" "refs/tags/$4" && git checkout -q FETCH_HEAD; }
      git checkout -q "$3"
      [[ $(git rev-parse HEAD) == "$3" ]]' _ "$work" "$engine_repo" "$engine_commit" "v$engine_version" || return 1
    engine_configure "$work" "$target" "$jobs" || return 1
    [[ -x $target/bin/radiance ]] || { note 'The build finished without a radiance program.'; return 1; }
    as_owner touch "$target/complete"
    as_owner rm -rf "${work:?}"
  fi
  as_owner ln -sfn "radiance-$engine_version/bin/radiance" "$root/engine/radiance"
  # Radiance loads its plugins from the folder that holds "kernels" and "architectures".
  home=$(find "$target" -type d -name architectures -printf '%h\n' | head -1)
  [[ -n $home && -d $home/kernels ]] || { note 'The build has no Radiance plugin folder.'; return 1; }
  as_owner ln -sfn "$home" "$root/engine/radiance_home"
}

# The GPU families in this server, such as gfx1201, separated by semicolons.
gpu_targets() {
  local tool
  for tool in "$rocm/bin/rocm_agent_enumerator" "$rocm/llvm/bin/amdgpu-arch" "$(command -v rocm_agent_enumerator || :)" "$(command -v amdgpu-arch || :)"; do
    [[ -x $tool ]] || continue
    if "$tool" 2>/dev/null | grep -E '^gfx[0-9a-f]+$' | grep -v '^gfx000$' | sort -u | paste -sd';' | grep .; then return 0; fi
  done
  return 1
}

engine_configure() {
  local work=$1 target=$2 jobs=$3 cc=() targets
  targets=$(gpu_targets) || { note 'ROCm does not report an AMD GPU, so there is nothing to build Radiance for. Check that "rocminfo" lists your GPUs.'; return 1; }
  note "GPUs: $targets"
  [[ -z $rocm_cc ]] || cc=(-DCMAKE_CXX_COMPILER="$rocm_cc" -DCMAKE_C_COMPILER="${rocm_cc%++}")
  logged 'Preparing the Radiance build...' as_owner env ROCM_PATH="$rocm" TMPDIR="$root/tmp" \
    cmake -S "$work" -B "$work/build" -G Ninja -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX="$target" -DRAD_GPU_TARGETS="$targets" "${cc[@]}" || return 1
  logged "Building Radiance with $jobs jobs. This can take half an hour or more..." as_owner env ROCM_PATH="$rocm" TMPDIR="$root/tmp" \
    cmake --build "$work/build" -j "$jobs" || return 1
  logged 'Installing Radiance in the Radyard folder...' as_owner cmake --install "$work/build" || return 1
}

as_owner_write() { (cd / && runuser -u "$owner" -- bash -c 'umask 077; cat > "$1"' _ "$1"); }

# Radyard numbers GPUs the way ROCm does. Linux can order them differently, so ask ROCm once.
map_gpus() {
  [[ ! -f $data/pci-order ]] || return 0
  local hipcc=$rocm/bin/hipcc order
  [[ -x $hipcc ]] || hipcc=$(command -v hipcc) || return 0
  as_owner env ROCM_PATH="$rocm" TMPDIR="$root/tmp" "$hipcc" --offload-arch=native "$root/src/tools/check-gpus.hip" -o "$root/bin/check-gpus" >> "$log" 2>&1 || return 0
  # The service gets the GPU groups from systemd, so this check needs them too.
  order=$(cd / && setpriv --reuid "$owner" --regid "$(id -g "$owner")" --groups "$(getent group render video | cut -d: -f3 | paste -sd,)" \
    "$root/bin/check-gpus" 2>> "$log") || { note 'The GPU check did not pass. See the log.'; return 0; }
  sed 's/^/    /' <<< "$order"
  awk '/^HIP /{print tolower($3)}' <<< "$order" | paste -sd, | as_owner_write "$data/pci-order"
}

start_engine() {
  if [[ ! -f $data/radiance.yaml ]]; then
    as_owner_write "$data/radiance.yaml" <<YAML
server:
  host: 127.0.0.1
  port: ${engine_url##*:}
# radyard-managed-fleet
memory:
  gpu-headroom-mib: 256
models: {}
YAML
  fi
  write_unit radyard-engine.service 'Radiance engine for Radyard' engine 'TimeoutStopSec=60
'
  systemctl daemon-reload
  systemctl enable -q radyard-engine.service
  systemctl restart radyard-engine.service

  for _ in {1..60}; do
    if curl -q -s --noproxy '*' --max-time 2 "$engine_url/health" 2>/dev/null | grep -q '"status"'; then return 0; fi
    sleep 1
  done
  journalctl -u radyard-engine.service -n 20 --no-pager -o cat >&2 || :
  return 1
}

setup_code() {
  local id
  id=$(systemctl show -p InvocationID --value radyard.service)
  journalctl "_SYSTEMD_INVOCATION_ID=$id" --no-pager -o cat 2>/dev/null | sed -n 's/^Setup code: //p' | tail -1
}

show_access() {
  local address code login=${SUDO_USER:-root}
  address=$(hostname -I 2>/dev/null | awk '{print $1}')
  web_port=$(recall web-port)
  say ''
  say 'To open Radyard from your own computer:'
  say '  1. Open a terminal there (PowerShell on Windows), run this and leave it open:'
  say "       ssh -N -L $web_port:127.0.0.1:$web_port $login@${address:-YOUR-SERVER}"
  say "  2. Open http://127.0.0.1:$web_port in your browser."
  code=$(setup_code)
  if [[ -n $code ]]; then
    say "  3. Enter this setup code to create your account: $code"
    say '     If it stops working, "radyard code" shows the current one.'
  fi
}

install_radyard() {
  check_machine
  find_rocm
  choose_place
  if [[ -n $(running_by_hand) ]]; then
    die 'Radyard is already running on this server, started by hand.' \
      'Stop it first (Ctrl+C in its terminals), then run this command again. Your data is kept.' \
      "Process numbers: $(running_by_hand | sort -un | paste -sd' ')"
  fi
  choose_engine
  step 'Checking what this server already has'
  check_dependencies
  describe_plan
  if [[ $check -eq 1 ]]; then say ''; say 'Nothing was changed.'; return; fi

  install -d -m 700 "$state"
  exec 9> "$state/lock"
  flock -n 9 || die 'The installer is already running.'
  log=$state/install.log
  printf '\n===== %s install =====\n' "$(date -u)" >> "$log"
  local free
  free=$(df -Pk "$(dirname "$root")" 2>/dev/null | awk 'END {print $4}')
  (( ${free:-0} > 4194304 )) || die "There is less than 4 GB free for $root."

  step 'Installing missing packages'
  if (( ${#missing[@]} )); then
    logged 'Refreshing the package list...' apt-get update || note 'Some package sources did not answer. Carrying on.'
    check_dependencies > /dev/null
  fi
  install_packages
  check_dependencies > /dev/null
  (( ${#missing[@]} == 0 )) || die "These are still missing after installing: ${missing[*]}"

  step 'Installing Radyard'
  make_place
  if [[ $data != "$root/data" ]]; then
    as_owner bash -c 'umask 077; cd "$1"; [[ -d before-setup ]] || { mkdir before-setup; for f in accounts.json presets.json gateway-keys.json radiance.yaml; do [[ ! -f $f ]] || cp -p "$f" before-setup/; done; }' _ "$data"
  fi
  if fetch_source; then
    fetch_blood
    build_radyard
  else
    note 'The newest version is already installed.'
  fi
  write_settings
  start_services
  install_command
  as_owner bwrap --unshare-all --ro-bind / / true 2>> "$log" ||
    note 'Ubuntu blocks the sandbox that Harness tasks use. Everything else works.'

  local engine_failed=0
  if [[ $engine_mode == build || $engine_mode == existing ]]; then
    step 'Setting up Radiance'
    if [[ $engine_mode == build ]] && ! build_engine; then engine_failed=1
    else
      map_gpus
      if ! start_engine; then engine_failed=1; fi
      systemctl restart radyard.service
      sleep 2
    fi
  fi

  step 'Radyard is installed'
  note 'It starts by itself when the server starts.'
  [[ $data == "$root/data" ]] || note "It uses your existing data in $data."
  if [[ $engine_failed -eq 1 ]]; then
    say ''
    say "Radiance is not working yet, so models can't run. The web app works without it."
    say "The reason is above and in $log. Run the same install command to try again."
  fi
  show_access
  say ''
  say 'To remove everything this installer added: sudo radyard uninstall'
  [[ $engine_failed -eq 0 ]]
}

# ---------- removing ----------

uninstall_radyard() {
  [[ -d $state && -n $(recall root)$(recall wanted-packages) ]] || die 'There is no Radyard from this installer on this server. Nothing was changed.'
  exec 9> "$state/lock"
  flock -n 9 || die 'The installer is still running.'
  log=$state/install.log
  printf '\n===== %s uninstall =====\n' "$(date -u)" >> "$log"
  root=$(recall root) owner=$(recall owner) data=$(recall data) workspaces=$(recall workspaces)
  local own_data=0 size answer keep=1 unit name
  if [[ -n $root ]]; then
    [[ $root == /*/* && ( ! -d $root || -f $root/$marker ) ]] || die "$root does not look like a Radyard folder. Nothing was changed."
    if [[ $data == "$root/data" && -d $data ]]; then own_data=1; fi
  fi

  step 'What this will do'
  note 'Remove the Radyard services, programs, build files and the radyard command.'
  [[ $(recall engine-mode) != build ]] || note 'Remove the Radiance that this installer built.'
  [[ -z $(recall added-packages) ]] || note 'Remove the packages this installer added, except any that something else uses now.'
  note 'Leave ROCm and everything that was here before alone.'
  if [[ $own_data -eq 1 ]]; then
    size=$(du -sh "$data" 2>/dev/null | cut -f1)
    if [[ $delete_data -eq 1 ]]; then note "DELETE accounts, presets, API keys, downloaded models and project folders ($size in $data)."
    else note "Keep accounts, presets, API keys and downloaded models ($size in $data)."; fi
  elif [[ -n $data ]]; then
    note "Keep $data. It was here before this installer."
  fi
  if terminal; then
    if [[ $own_data -eq 1 && $delete_data -eq 1 ]]; then
      answer=$(ask 'This cannot be undone. Type DELETE to delete your data as well:')
      [[ $answer == DELETE ]] || die 'Stopped. Nothing was changed.'
    else
      answer=$(ask 'Uninstall Radyard? [y/N]')
      [[ $answer == [yY]* ]] || die 'Stopped. Nothing was changed.'
    fi
  elif [[ $yes -eq 0 ]]; then
    die 'There is no terminal to ask on. Add --yes to go ahead.'
  fi
  if [[ $own_data -eq 0 || $delete_data -eq 1 ]]; then keep=0; fi

  step 'Removing Radyard'
  for unit in "${units[@]}"; do
    [[ -f /etc/systemd/system/$unit ]] || continue
    systemctl disable -q --now "$unit" 2>> "$log" || :
    rm -f "/etc/systemd/system/${unit:?}"
  done
  systemctl daemon-reload
  systemctl reset-failed 'radyard*' 2>/dev/null || :
  if [[ -n $(recall command) ]]; then rm -f /usr/local/bin/radyard "${state:?}/command"; fi
  if [[ -n $root && -d $root ]]; then
    for name in app bin src src.new src.old engine toolchain home tmp local.conf; do rm -rf -- "${root:?}/${name:?}"; done
    if [[ $keep -eq 0 ]]; then
      if [[ $delete_data -eq 1 && $own_data -eq 1 ]]; then rm -rf -- "${root:?}/data" "${root:?}/workspaces"; fi
      rm -f -- "${root:?}/${marker:?}"
      rmdir "$root/workspaces" "$root/data" 2>/dev/null || :
      rmdir "$root" 2>/dev/null || note "Kept $root, because it has other files in it."
    fi
  fi
  note 'Services and files removed.'
  if [[ -n $(recall wanted-packages) ]]; then remove_packages; fi

  if [[ $keep -eq 1 ]]; then
    rm -f "${state:?}/engine-mode" "${state:?}/engine-url" "${state:?}/engine-dir" "${state:?}/engine-port" "${state:?}/web-port"
    step 'Radyard is uninstalled. Your data is still here'
    note "$data"
    [[ -z $(recall created-account) ]] || note "The account $owner stays too, because it owns that folder."
    note 'Installing again picks it up. To delete it as well:'
    note "curl -fsSL $raw_url | sudo bash -s uninstall --delete-data"
  else
    local account
    account=$(recall created-account)
    if [[ -n $account ]] && getent passwd "$account" >/dev/null; then userdel "$account" 2>> "$log" || note "The account $account could not be removed."; fi
    rm -rf -- /var/lib/radyard-setup
    step 'Radyard is uninstalled'
    [[ -z $data || $own_data -eq 1 ]] || note "Your data is still in $data."
  fi
}

# ---------- everyday commands ----------

show_status() {
  local unit
  for unit in "${units[@]}"; do
    [[ -f /etc/systemd/system/$unit ]] || continue
    printf '%-28s %s\n' "$(systemctl show -p Description --value "$unit")" "$(systemctl is-active "$unit" || :)"
  done
  [[ $(recall engine-mode) != connect ]] || printf '%-28s %s\n' Radiance "$(recall engine-url), not managed by Radyard"
  show_access
}

installed_here() {
  root=$(recall root) owner=$(recall owner) data=$(recall data) owner_home=$(recall root)/home
  [[ -n $root && -f $root/local.conf ]] || die 'Radyard is not installed on this server.'
}

main() {
  local action=install file
  case ${1:-} in
    install|uninstall|status|code|logs|restart|reset-password|restore-backup) action=$1; shift ;;
    -h|--help|help) usage; exit 0 ;;
    *) if [[ $0 == "$command_path" ]]; then usage; exit 0; fi ;;
  esac
  dir='' data='' fresh=0 no_engine=0 build_engine=0 engine_url='' engine_dir='' check=0 yes=0 delete_data=0 log=/dev/null rest=()
  while (( $# )); do
    case $1 in
      --dir) dir=${2:?--dir needs a path}; shift ;;
      --data) data=${2:?--data needs a path}; shift ;;
      --engine-url) engine_url=${2:?--engine-url needs an address}; shift ;;
      --fresh) fresh=1 ;;
      --no-engine) no_engine=1 ;;
      --build-engine) build_engine=1 ;;
      --check) check=1 ;;
      --yes|-y) yes=1 ;;
      --delete-data) delete_data=1 ;;
      -h|--help) usage; exit 0 ;;
      -*) die "Unknown option $1. See --help." ;;
      *) rest+=("$1") ;;
    esac
    shift
  done
  if (( EUID != 0 )); then
    [[ -f $0 ]] || die 'Run this with sudo.'
    die "Run this with sudo: sudo $0 $action ${rest[*]}"
  fi
  case $action in
    install) install_radyard ;;
    uninstall) uninstall_radyard ;;
    status) installed_here; show_status ;;
    code)
      installed_here
      file=$(setup_code)
      if [[ -n $file ]]; then say "$file"; else say 'There is no setup code, because an administrator account exists or Radyard is not running.'; fi ;;
    logs) exec journalctl -u 'radyard*' -n 200 --no-pager -o short-iso ;;
    restart) installed_here; systemctl restart 'radyard*.service'; say 'Restarted.' ;;
    reset-password) installed_here; as_owner "$root/src/tools/run-host" reset-password "${rest[@]}" ;;
    restore-backup)
      installed_here
      [[ -f ${rest[0]:-} ]] || die 'Name the backup file: radyard restore-backup FILE'
      as_owner_write "$root/tmp/restore.json" < "${rest[0]}"
      as_owner "$root/src/tools/run-host" restore-backup "$root/tmp/restore.json" || { rm -f "${root:?}/tmp/restore.json"; exit 1; }
      rm -f "${root:?}/tmp/restore.json"
      systemctl restart radyard.service
      say 'Radyard restarted with the backup.' ;;
  esac
}

# Everything is read before anything runs, so a download that breaks off does nothing.
main "$@"
exit
