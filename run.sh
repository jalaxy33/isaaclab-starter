#!/usr/bin/env bash
#   ./run.sh isaaclab list_envs
#   ./run.sh python scripts/tests/kit_smoke.py
set -euo pipefail
# readlink -f: a symlinked invocation must still find its siblings.
script_dir="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"
cd "$script_dir"

export OMNI_KIT_ACCEPT_EULA="${OMNI_KIT_ACCEPT_EULA:-YES}"
# Uncomment to pull Nucleus assets from the China mirror on first run.
# export ISAACSIM_ASSET_REGION_PROFILE=china

. "$script_dir/scripts/env.sh"

# --frozen would skip the sync a fresh checkout needs.
exec uv run --extra isaacsim "$@"
