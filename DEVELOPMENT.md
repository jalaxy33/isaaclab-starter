# DEVELOPMENT

维护本目录时看这里。日常使用见 [README.md](README.md)。

## 脚本

根目录的 `run` 是唯一入口，`./run --help` 自述它接受的开关。其余都在 `scripts/`：可执行的是维护工具，
各自头部说明用途和参数；`scripts/tests/` 放脚本自身的测试。三个被 source 的片段（`env.sh`、
`git-mirror.sh`、`arch-shim/env.sh`）不可执行，直接跑会被拦住——新增入口点 source `env.sh` 即可，
不要复制里面的设置。

不在这里列脚本清单：加一个文件就要改两处，迟早忘。用 `ls scripts/` 或看各自头部。

改过 `scripts/` 之后跑 `scripts/tests/selftest.sh`；改过配置或升级依赖之后跑 `scripts/check.sh`
（它不带参数等于 `all`，不含 `sim`），再跑下面「override 块」末尾那三条命令。

`sim` 需要装完 isaacsim extra（`.venv` 共约 25 GB）和 GPU，已在本机验证通过；换机器后需要重跑。
两个只对 `check.sh` 有用的开关：`ISAACLAB_CHECKOUT=` 指定库源码路径（不存在时相关断言自动跳过），
`GIT_MIRROR=` 换镜像或置空。

## 自己的任务

不在这个仓库里写。用标品生成器，它会带上入口点和任务注册：

```bash
./run isaaclab --new            # 交互式
./run isaaclab --new --help     # 非交互可用 --non_interactive 加一串参数
```

## 配置约束

`uv.toml` 放索引（`[[index]]`、`index-strategy`、`prerelease`），`pyproject.toml` 的 `[tool.uv]`
放 `override-dependencies`。这不是随便分的：

- uv 一旦发现 `uv.toml`，pyproject 里的索引组键会被丢掉；反过来，`uv.toml` 里的
  `override-dependencies` 会被静默忽略。
- override 必须排在文件里任何 `[[...]]` 表之前，否则会并进最后一个 index 表而失效。
- 两个文件并存时 uv 打印一条 warning，说 `[tool.uv]` 的字段被 `uv.toml` 覆盖。这条是错的，
  `check.sh lock` 断的就是 override 确实生效。
- `UV_HTTP_TIMEOUT=600` 是必需的：NVIDIA 大 wheel 会被 uv 默认的 30 秒超时打断，而 uv 没有对应
  的配置键，只能由 `env.sh` 导出。
- git 依赖用 git 的环境变量注入（`GIT_CONFIG_*`）走镜像，不写任何配置文件，所以父 shell 的
  `git push` / `git pull` 不受影响；`uv.lock` 里仍是 github 原始 URL。

### override 块

必须逐字取自**与所装 wheel 对应的 tag**：`git show v3.0.0:pyproject.toml`。升 IsaacLab 时同时改
`pyproject.toml` 的 `isaaclab` 版本和这一块。

从开发分支抄来的块能通过解析，然后在运行时撞 API 漂移，实测两种表现：

- `newton` 版本不对 → `cannot import name 'Clamping' from 'newton.actuators'`
- `mujoco-warp` 版本不对 → Warp 报 `contact_force_fn` 重载不匹配

缺了整个块则安静地退回 isaaclab 3.0.0rc1 + isaacsim 6.1.0.0。这三种里只有最后一种会被
`check.sh lock` 挡住，前两种只有真跑一个环境才会暴露。

改完依赖后跑这三条：

```bash
./run isaaclab example markers --max_steps 30 --visualizer none
./run isaaclab example ray-caster --max_steps 30 --visualizer none
./run isaaclab zero_agent --task Isaac-Cartpole-Direct --num_envs 8 --max_steps 20
```

`--visualizer none` 就是无界面（`--headless` 这个参数不存在）。示例资产缓存在 `/tmp/https/`，
tmpfs，重启后要重下；慢的时候打开 `run` 里注释掉的 `ISAACSIM_ASSET_REGION_PROFILE=china`。
