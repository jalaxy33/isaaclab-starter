# isaaclab-starter

Template for consuming Isaac Lab as a dependency. Local adaptations live in this
directory; new projects copy the config and scripts from here and keep their own task
code in their own repo.

## Install

```bash
./scripts/sync.sh                    # base: 191 packages, .venv ~7 GB
./scripts/sync.sh --extra isaacsim   # with Isaac Sim: 276 packages, .venv ~25 GB
./run --sync                         # same as the previous line
```

Both load `scripts/env.sh` first: its timeout and mirror settings are what make the
install work. Do not run `uv sync` directly — without the extra it removes Isaac Sim.

## Run

```bash
./run isaaclab list_envs --all | grep Cartpole
./run isaaclab train --rl_library rsl_rl --task Isaac-Cartpole-Direct
./run --empty        # Isaac Sim editor, empty scene
./run --help
```

Write your own tasks with `./run isaaclab --new`. Git dependencies go through a mirror by
default; `GIT_MIRROR= ./run ...` disables it. `./scripts/check.sh` asserts the environment
still is what it should be.
