#!/usr/bin/env bash
# Check the workflow: each stage asserts one claim about this project.
#
#   ./scripts/check.sh cfg         index routing comes from ./uv.toml, global config untouched  (~1 min, metadata only)
#   ./scripts/check.sh lock        resolution is the intended one and lands in uv.lock          (~1 min, metadata only)
#   ./scripts/check.sh portable    a lock with official URLs can be produced per command        (~1 min, metadata only)
#   ./scripts/check.sh deps        install isaaclab from the wheel, not from a checkout         (~4 GB, ~10 min)
#   ./scripts/check.sh task        our task package is discovered through the entry point       (seconds)
#   ./scripts/check.sh git-mirror  git deps go through the mirror, no config file written       (~1 min, small clone)
#   ./scripts/check.sh sim         Kit starts and loads extensions without soname errors        (+.venv ~25 GB, GPU)
#   ./scripts/check.sh all         cfg lock git-mirror deps task (sim left out)
#   ./scripts/check.sh status      what is currently installed, changes nothing
set -euo pipefail
script_dir="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"
cd "$script_dir/.."

. "$script_dir/env.sh"

ISAACLAB_CHECKOUT="${ISAACLAB_CHECKOUT:-/SDA/Repos/company/isaac/IsaacLab}"
GLOBAL_UV_CONFIG="$HOME/.config/uv/uv.toml"

pass() { printf 'PASS  %s\n' "$*"; }
fail() { printf 'FAIL  %s\n' "$*" >&2; exit 1; }
note() { printf '      %s\n' "$*"; }

locked_version() {
  awk -v p="$1" '/^name = / { n = $3 } n == "\"" p "\"" && /^version = / { print $3; exit }' "${2:-uv.lock}" 2>/dev/null | tr -d '"'
}

version_at_least() { printf '%s\n%s\n' "$2" "$1" | sort -V -C; }

has_cu130() { grep -qE '^version = "[0-9.]+\+cu130"$' "$1" 2>/dev/null; }

file_state() {
  if [ -e "$1" ]; then md5sum "$1" | cut -d' ' -f1; else echo none; fi
}

assert_unchanged() { # <label> <path> <state before>
  [ "$(file_state "$2")" = "$3" ] || fail "$1 changed: $2"
  pass "$1 unchanged"
}

probe_dirs=()
cleanup() {
  [ "${#probe_dirs[@]}" -eq 0 ] || rm -rf "${probe_dirs[@]}"
}
trap cleanup EXIT

probe_project() { # <dependency>...  -> path of a throwaway project pinned to python 3.12
  local dir dep
  dir="$(mktemp -d)"
  probe_dirs+=("$dir")
  {
    printf '[project]\nname = "probe"\nversion = "0.0.0"\nrequires-python = ">=3.12,<3.13"\ndependencies = [\n'
    for dep in "$@"; do printf '    "%s",\n' "$dep"; done
    printf ']\n\n[tool.uv]\nindex-strategy = "unsafe-best-match"\n'
  } > "$dir/pyproject.toml"
  printf '%s' "$dir"
}

checkout_present() { git -C "$ISAACLAB_CHECKOUT" rev-parse --git-dir >/dev/null 2>&1; }

assert_checkout_clean() { # <pass message>; a missing checkout is not a failure
  if ! checkout_present; then
    note "no git checkout at $ISAACLAB_CHECKOUT, skipping"
    return 0
  fi
  local dirty
  dirty="$(git -C "$ISAACLAB_CHECKOUT" status --porcelain)"
  [ -z "$dirty" ] || fail "IsaacLab checkout changed: $(printf '%s' "$dirty" | head -3)"
  pass "$1"
}

PORTABLE_LOCK_FLAGS=(
  --default-index https://pypi.org/simple
  --index pytorch-cu130=https://download.pytorch.org/whl/cu130
  --index https://pypi.nvidia.com
)

check_cfg() {
  echo "== index routing is project-local =="
  [ -f uv.toml ] || fail "uv.toml is missing: the index config is the thing under test"
  local global_before tmp
  global_before="$(file_state "$GLOBAL_UV_CONFIG")"

  # torch+cu130 exists only on the extra index declared in ./uv.toml, so that build
  # showing up in a fresh lock is what proves which file supplied the index.
  tmp="$(probe_project 'torch==2.11.0')"
  cp uv.toml "$tmp/"
  ( cd "$tmp" && uv lock >/dev/null 2>&1 ) || note "uv lock failed in the probe project"
  local with_cu130=no without_cu130=no
  has_cu130 "$tmp/uv.lock" && with_cu130=yes
  grep -q 'mirror.sjtu.edu.cn' "$tmp/uv.lock" 2>/dev/null && note "torch wheel URL points at mirror.sjtu.edu.cn"

  mv "$tmp/uv.toml" "$tmp/uv.toml.off"
  ( cd "$tmp" && uv lock --refresh >/dev/null 2>&1 ) || true
  has_cu130 "$tmp/uv.lock" && without_cu130=yes

  note "cu130 torch build with ./uv.toml:    $with_cu130"
  note "cu130 torch build without ./uv.toml: $without_cu130"
  [ "$with_cu130" = yes ] || fail "with ./uv.toml torch did not resolve to the cu130 build"
  [ "$without_cu130" = no ] || fail "torch resolved to cu130 without ./uv.toml, so the index came from somewhere else"
  pass "project uv.toml supplied the pytorch-cu130 index (the user config alone does not)"

  assert_unchanged "user config ($GLOBAL_UV_CONFIG)" "$GLOBAL_UV_CONFIG" "$global_before"
  assert_checkout_clean "IsaacLab checkout is clean ($ISAACLAB_CHECKOUT)"
}

check_lock() {
  echo "== the lock holds the intended resolution =="
  local start=$SECONDS
  uv lock
  note "resolved in $((SECONDS - start))s"

  # Catches the silent failure mode: without the override block the resolver happily
  # settles on isaaclab 3.0.0rc1 + isaacsim 6.1.0.0 and every URL looks fine.
  local isaaclab isaacsim urllib3 newton mujoco_warp
  isaaclab="$(locked_version isaaclab)"
  isaacsim="$(locked_version isaacsim)"
  urllib3="$(locked_version urllib3)"
  newton="$(locked_version newton)"
  mujoco_warp="$(locked_version mujoco-warp)"
  note "isaaclab=$isaaclab isaacsim=$isaacsim urllib3=$urllib3 newton=$newton mujoco-warp=$mujoco_warp"

  [ "$isaaclab" = "3.0.0" ] || fail "isaaclab resolved to $isaaclab, expected the 3.0.0 release"
  pass "isaaclab is the released 3.0.0 wheel"
  [ "$isaacsim" = "6.2.0.0" ] || fail "isaacsim resolved to $isaacsim, expected 6.2.0.0 (overrides not applied?)"
  pass "isaacsim is 6.2.0.0"
  version_at_least "$urllib3" 2.8.0 || fail "urllib3 $urllib3 is below the 2.8.0 override"
  pass "urllib3 override applied ($urllib3)"
  # These two are what a rollout actually exercises; a dev-checkout override block
  # satisfies the solver with versions the released wheel cannot import.
  [ "$newton" = "1.6.1" ] || fail "newton resolved to $newton, expected the 1.6.1 release"
  pass "newton is the 1.6.1 release"
  [ "$mujoco_warp" = "3.12.0" ] || fail "mujoco-warp resolved to $mujoco_warp, expected 3.12.0"
  pass "mujoco-warp matches newton 1.6.1"
  has_cu130 uv.lock || fail "no +cu130 torch build in the lock"
  pass "torch is the cu130 build"
  grep -q 'pypi.nvidia.cn' uv.lock || fail "no pypi.nvidia.cn URLs: the NVIDIA index did not come from ./uv.toml"
  pass "NVIDIA packages come from pypi.nvidia.cn"
  if grep -q "$ISAACLAB_CHECKOUT" uv.lock; then
    fail "uv.lock references the local checkout"
  fi
  pass "no local checkout paths in uv.lock"
}

check_portable() {
  echo "== portable lock, produced per command =="
  [ -f uv.lock ] || uv lock
  cp uv.lock uv.lock.mirror
  if ! uv lock --refresh "${PORTABLE_LOCK_FLAGS[@]}"; then
    mv uv.lock.mirror uv.lock
    fail "the portable relock failed; the mirror-flavored uv.lock was restored"
  fi
  local hits
  hits="$(grep -cE 'mirror.sjtu.edu.cn|mirrors.cloud.tencent.com|pypi.nvidia.cn' uv.lock || true)"
  note "mirror URLs in the portable lock: $hits"
  [ "$hits" = "0" ] || fail "the CLI overrides did not fully replace the indexes; add the missing --index entries"
  pass "CLI overrides produced a lock with official URLs"
  mv uv.lock.mirror uv.lock
  note "restored the mirror-flavored uv.lock"
}

check_deps() {
  echo "== the dependency is the released wheel, not a checkout =="
  "$script_dir/sync.sh"
  uv run --no-sync python - <<'PY'
import importlib.metadata as m
import pathlib

import isaaclab

dist = m.distribution("isaaclab")
print(f"      isaaclab {dist.version} from {dist._path.parent}")
print(f"      isaaclab.__file__ = {pathlib.Path(isaaclab.__file__).parent}")
assert ".venv" in str(dist._path), "isaaclab did not come from the project venv"
PY
  pass "isaaclab installed from the wheel"
  assert_checkout_clean "checkout still clean after install"
}

check_task() {
  echo "== project code mounts through the entry point =="
  # Same environment resolution as the assertions below, and no traceback when the
  # project simply has not been installed yet.
  if ! uv run --no-sync python -c "import labprobe, isaaclab" >/dev/null 2>&1; then
    fail "labprobe/isaaclab not importable here; run ./scripts/sync.sh first"
  fi
  uv run --no-sync python - <<'PY'
import importlib.metadata as m

import gymnasium as gym

groups = {ep.name: ep.value for ep in m.entry_points(group="isaaclab.tasks")}
print(f"      isaaclab.tasks entry points: {groups}")
assert "labprobe" in groups, "labprobe entry point not installed"
import labprobe.tasks  # noqa: F401

assert "LabProbe-Cartpole-Direct" in gym.registry, "task id was not registered"
print("      LabProbe-Cartpole-Direct registered")
PY
  pass "entry point loaded and task registered"
  note "next: ./run.sh isaaclab list_envs --all | grep LabProbe   (needs the isaacsim extra)"
}

check_git_mirror() {
  echo "== git dependencies use the mirror, no config written =="
  local gitconfig="$HOME/.gitconfig" projectconfig=.git/config
  [ -z "${GIT_CONFIG_GLOBAL:-}" ] || gitconfig="$GIT_CONFIG_GLOBAL"
  local global_before project_before tmp had_gitconfig=no had_projectconfig=no

  [ ! -e "$gitconfig" ] || { had_gitconfig=yes; global_before="$(file_state "$gitconfig")"; }
  [ ! -e "$projectconfig" ] || { had_projectconfig=yes; project_before="$(file_state "$projectconfig")"; }

  tmp="$(probe_project 'six @ git+https://github.com/benjaminp/six.git')"

  # Negative control. --no-cache forces a real clone, so a warm uv cache cannot fake it.
  if (
    export GIT_CONFIG_COUNT=1
    export GIT_CONFIG_KEY_0='url.https://dead.invalid/.insteadOf'
    export GIT_CONFIG_VALUE_0='https://github.com/'
    cd "$tmp" && uv lock --no-cache >/dev/null 2>&1
  ); then
    fail "uv fetched from github.com despite the injected rewrite"
  fi
  pass "uv's git fetch honours the injected rewrite"

  # Mirrors hiccup; retry once before calling it a failure.
  local log="$tmp/mirror.log" attempt
  for attempt in 1 2; do
    if ( cd "$tmp" && uv lock --no-cache >"$log" 2>&1 ); then
      break
    fi
    [ "$attempt" = 1 ] && sleep 5
  done
  if [ "$attempt" = 2 ] && ! grep -q "Resolved" "$log"; then
    tail -5 "$log" >&2
    fail "the configured mirror (${GIT_MIRROR-https://v4.gh-proxy.org/}) could not fetch from github"
  fi
  pass "mirror ${GIT_MIRROR-https://v4.gh-proxy.org/} serves git dependencies"

  if [ "$had_gitconfig" = yes ]; then
    assert_unchanged "git config ($gitconfig)" "$gitconfig" "$global_before"
  else
    note "no $gitconfig, nothing to compare"
  fi
  if [ "$had_projectconfig" = yes ]; then
    assert_unchanged "this repo's .git/config" "$projectconfig" "$project_before"
  else
    note "this directory is not a git repository, nothing to compare"
  fi
}

check_sim() {
  echo "== Kit starts with the project-local soname shim =="
  local log
  log="$(mktemp)"
  probe_dirs+=("$log")
  if ! timeout 600 ./run.sh python scripts/tests/kit_smoke.py 2>&1 | tee "$log"; then
    tail -5 "$log" >&2
    fail "the Kit smoke test did not finish, see $log"
  fi
  if grep -qE 'libnsl\.so\.2|libxml2\.so\.2' "$log"; then
    fail "soname errors still present, see $log"
  fi
  pass "no libnsl.so.2 / libxml2.so.2 failures"
  grep -q 'kit-smoke: extensions loaded' "$log" || fail "Kit did not reach the end of the smoke test, see $log"
  pass "Kit started and shut down cleanly"
  note "log: $log"
}

check_status() {
  echo "== installed state =="
  uv pip list 2>/dev/null | grep -Ei '^(isaaclab|isaacsim|torch|newton) ' || note "nothing matched (venv empty or not synced)"
  ls -l scripts/arch-shim/lib 2>/dev/null || note "scripts/arch-shim/lib not created yet (run.sh creates it)"
}

case "${1:-all}" in
  cfg) check_cfg ;;
  lock) check_lock ;;
  portable) check_portable ;;
  deps) check_deps ;;
  task) check_task ;;
  git-mirror) check_git_mirror ;;
  sim) check_sim ;;
  status) check_status ;;
  all)
    check_cfg
    check_lock
    check_git_mirror
    check_deps
    check_task
    note "sim stage left out of 'all': it needs the isaacsim extra and a GPU"
    ;;
  *) fail "unknown stage: $1" ;;
esac
