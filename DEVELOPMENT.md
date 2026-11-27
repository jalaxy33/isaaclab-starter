# DEVELOPMENT

维护本目录时看这里。日常使用见 [README.md](README.md)。

## 脚本

| 路径 | 用途 | 何时跑 |
|---|---|---|
| `run.sh` | 主入口：透传 `uv run --extra isaacsim`，另带 `--empty`（编辑器空场景）、`--sync`（装依赖）、`--help` | 日常 |
| `scripts/sync.sh` | 装依赖，`uv sync` 直通；不带 `--extra isaacsim` 时只要 base | 装/改依赖 |
| `scripts/check.sh` | 断言环境符合预期，不改动任何东西 | 改过配置、升过 IsaacLab、换过机器、出问题 |
| `scripts/tests/selftest.sh` | 断言脚本自身在异常环境下的行为 | 改过 `scripts/` 之后 |
| `scripts/env.sh` | 被 source 的环境定义（超时、镜像、soname） | 不直接跑 |
| `scripts/git-mirror.sh` | 被 source：git 依赖走镜像 | 不直接跑 |
| `scripts/arch-shim/` | 被 source：补 Isaac Sim 需要的 `.so.2`，带生成物 `lib/` | 不直接跑 |
| `scripts/tests/kit_smoke.py` | 无界面起 Kit 一次然后退出 | 由 `check.sh sim` 调用 |
| `labprobe/` | 一次性脚手架：一个模块，通过入口点注册任务 | 不直接跑 |

`labprobe/` 不是项目源码树，是探针。它存在的唯一目的是证明"项目自己的任务可以挂在库外面"，
所以用 flat layout 放在根目录而不是 `src/`。真项目从这里抄形状，不复用代码。

`scripts/check.sh` 各 stage 断言什么、花多少时间，列在它自己的头部（`./scripts/check.sh` 不带参数等于
`all`，不含 `sim`）。两个只对它有用的开关：`ISAACLAB_CHECKOUT=` 指定库源码路径（不存在时相关断言
自动跳过），`GIT_MIRROR=` 换镜像或置空。

`sim` 需要装完 isaacsim extra（`.venv` 共约 25 GB）和 GPU，已在本机验证通过；换机器后需要重跑。

三个 `env.sh` / `git-mirror.sh` / `arch-shim/env.sh` 是不可执行的片段，直接跑会被拦住。新增入口点
source `env.sh` 即可，不要复制里面的设置。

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
./run.sh isaaclab example markers --max_steps 30 --visualizer none
./run.sh isaaclab example ray-caster --max_steps 30 --visualizer none
./run.sh isaaclab zero_agent --task LabProbe-Cartpole-Direct --num_envs 8 --max_steps 20
```

`--visualizer none` 就是无界面（`--headless` 这个参数不存在）。示例资产缓存在 `/tmp/https/`，
tmpfs，重启后要重下；慢的时候打开 `run.sh` 里注释掉的 `ISAACSIM_ASSET_REGION_PROFILE=china`。
