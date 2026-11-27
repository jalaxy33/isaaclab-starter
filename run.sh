#!/usr/bin/env bash
#   ./run.sh isaaclab list_envs
#   ./run.sh python scripts/tests/kit_smoke.py
#   ./run.sh --empty          open the Isaac Sim editor with an empty stage
#   ./run.sh --sync           install or update dependencies
#   ./run.sh --help
set -euo pipefail
# readlink -f: a symlinked invocation must still find its siblings.
script_dir="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"
cd "$script_dir"

export OMNI_KIT_ACCEPT_EULA="${OMNI_KIT_ACCEPT_EULA:-YES}"
# Uncomment to pull Nucleus assets from the China mirror on first run.
# export ISAACSIM_ASSET_REGION_PROFILE=china

. "$script_dir/scripts/env.sh"

usage() {
  cat <<'USAGE'
usage: run.sh <command> [args...]   run through uv with the isaacsim extra
       run.sh --empty [args...]     open the Isaac Sim editor with an empty stage
       run.sh --sync [args...]      install or update dependencies (adds --extra isaacsim)
       run.sh --help                this message

examples:
  run.sh isaaclab list_envs --all
  run.sh isaaclab train --rl_library rsl_rl --task LabProbe-Cartpole-Direct
  run.sh isaaclab example markers --max_steps 30 --visualizer none
USAGE
}

case "${1:-}" in
  ""|--help|-h)
    usage
    exit 0
    ;;
  --sync)
    shift
    exec "$script_dir/scripts/sync.sh" --extra isaacsim "$@"
    ;;
  --empty|-e)
    shift
    exec uv run --extra isaacsim isaacsim "$@"
    ;;
  *)
    # --frozen would skip the sync a fresh checkout needs.
    exec uv run --extra isaacsim "$@"
    ;;
esac
