# isaaclab-starter

把 Isaac Lab 当依赖库用的环境模板。本机需要的适配都在这个目录里，不改全局 uv / git
配置，也不改 IsaacLab 的 checkout；新项目从这里拷配置和脚本，任务代码写在项目自己那边。

## 安装

```bash
./scripts/sync.sh                    # base：191 个包，.venv 约 7 GB
./scripts/sync.sh --extra isaacsim   # 共 276 个包，.venv 约 25 GB
./run --sync                         # 同上一行
```

装依赖一律走 `./scripts/sync.sh`（或 `./run --sync`，两者等价）：它先加载 `scripts/env.sh`，
其中的超时和镜像设置是安装成功的必要条件。**装了 Isaac Sim 之后，同步也要带
`--extra isaacsim`**，否则 `uv sync` 会把它卸载。装坏了、或者怀疑环境不对，跑
`./scripts/check.sh`。

## 运行

```bash
./run isaaclab list_envs --all | grep Cartpole
./run isaaclab train --rl_library rsl_rl --task Isaac-Cartpole-Direct
./run --empty        # Isaac Sim 编辑器，空场景
./run --help
```

自己的任务用生成器：`./run isaaclab --new`。git 依赖默认走镜像，`GIT_MIRROR= ./run ...` 关掉。
