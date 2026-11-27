"""Tasks owned by this project, loaded through the `isaaclab.tasks` entry point.

Re-uses an upstream environment to keep the probe small; a real project registers its
own env and cfg classes here.
"""

import gymnasium as gym

gym.register(
    id="LabProbe-Cartpole-Direct",
    entry_point="isaaclab_tasks.core.cartpole.cartpole_direct_env:CartpoleEnv",
    disable_env_checker=True,
    kwargs={
        "env_cfg_entry_point": "isaaclab_tasks.core.cartpole.cartpole_direct_env_cfg:CartpoleEnvCfg",
        "default_agent": "rsl_rl",
    },
)
