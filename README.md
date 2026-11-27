# isaaclab-dep

把 Isaac Lab 当依赖库用的例子项目。本机需要的适配都在这个目录里，不改全局 uv / git
配置，也不改 IsaacLab 的 checkout。

## 安装

```bash
./scripts/sync.sh                    # base：191 个包，.venv 约 7 GB
./scripts/sync.sh --extra isaacsim   # 共 276 个包，.venv 约 25 GB
```

装依赖一律走 `./scripts/sync.sh`：它先加载 `scripts/env.sh`，其中的超时和镜像设置
是安装成功的必要条件。**装了 Isaac Sim 之后，同步也要带 `--extra isaacsim`**，否则
`uv sync` 会把它卸载。装坏了、或者怀疑环境不对，看 [`DEVELOPMENT.md`](DEVELOPMENT.md)。

## 运行

```bash
./run isaaclab list_envs --all | grep Cartpole
./run isaaclab train --rl_library rsl_rl --task Isaac-Cartpole-Direct
./run --empty                     # Isaac Sim 编辑器，空场景
./run --help
```

`run` 固定带 `--extra isaacsim`，`./run --sync` 是装依赖的等价入口（同样带
`--extra isaacsim`，所以不会误卸载 Isaac Sim；只要 base 用 `./scripts/sync.sh`）。
跑轻量命令（不需要 Kit）时用 `uv run --no-sync <cmd>`，避免引入 Isaac Sim。

自己的任务不在这个仓库里写，用生成器：`./run isaaclab --new`。

git 依赖默认走 GitHub 镜像，可切换或关闭：

```bash
GIT_MIRROR=https://ghfast.top/ ./run ...
GIT_MIRROR= ./run ...
```

## 换成自己的 fork

改 `pyproject.toml` 里的一行（`rev` 用 tag 或 commit，不用分支），然后
`./scripts/sync.sh` 重装：

```toml
[tool.uv.sources]
isaaclab = { git = "https://github.com/<you>/IsaacLab", rev = "v3.0.0-arch1", subdirectory = "tools/wheel_builder" }
```
