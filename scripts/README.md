# scripts

日常只用两个：`sync.sh` 装依赖，`../run.sh` 跑东西。其余是维护和排障用的，装完就不必再碰。

## check.sh

`check.sh` 不改变任何东西，只断言当前环境是不是预期的样子。它回答的是"我改过
`uv.toml` / 升过 IsaacLab / 换过机器之后，还成立吗"，所以出问题时才需要跑。

```
./scripts/check.sh cfg         索引来自 uv.toml，用户配置与库 checkout 都没动      ~1 min，仅元数据
./scripts/check.sh lock        lock 是预期版本（isaaclab 3.0.0 / isaacsim 6.2.0.0
                               / urllib3 2.8.0 / newton 走 git override / torch +cu130）
./scripts/check.sh portable    命令行覆盖索引能产出官方 URL 的 lock，包集合不变     ~1 min，仅元数据
./scripts/check.sh deps        isaaclab 来自 .venv 里的 wheel，不是 checkout       ~4 GB / 10 min
./scripts/check.sh task        入口点被识别、LabProbe 任务注册成功                 秒级
./scripts/check.sh git-mirror  git 依赖走镜像；全局与本仓库的 git 配置未变          ~1 min，小仓库
./scripts/check.sh sim         Kit 起得来，日志无 libnsl.so.2 / libxml2.so.2        ~11 GB，需 GPU
./scripts/check.sh status      当前装了什么，不判定
./scripts/check.sh all         cfg lock git-mirror deps task（不含 sim）
```

`deps` 会调 `sync.sh`，其余阶段不改动项目。临时目录在退出时统一清掉。

`sim` 需要那 11 GB 的 Isaac Sim 和 GPU，**尚未验证**；其余阶段均已通过。

两个开关只在跑 check 时有用：

- `ISAACLAB_CHECKOUT=` 库源码路径。默认是本机那个；路径不存在时相关断言自动跳过而不是假通过。
- `GIT_MIRROR=` 换镜像或置空关掉，`git-mirror` 阶段用的是同一个值。

## tests/selftest.sh

`check.sh` 验证的是环境，`selftest.sh` 验证的是**这些脚本自己**在异常环境下的行为：
没有 `uv`、镜像地址少个斜杠、路径带空格、软链调用、装了一半、`.git/config` 不存在、
lock 重写中途失败。不装任何东西，秒级完成。

```bash
./scripts/tests/selftest.sh
```

改脚本之后跑它。它曾经抓到过真问题（批量改路径把 `$1/scripts/...` 改错、假 PASS、
半途失败留下改了一半的 `uv.lock`），所以别当摆设。

## 其余

- `env.sh`、`git-mirror.sh`、`arch-shim/env.sh` 都是被 source 的片段，不可执行，直接跑会被拦住。
  新增入口点时 source `env.sh` 即可，不要复制里面的设置。
- `arch-shim/` 是唯一带生成物的目录（`lib/`，已 gitignore），也是唯一能整体拷到别的项目的单元：
  别的发行版上它是空转，在 Arch 上补 Isaac Sim 需要的 `.so.2`。

## 配置为分两处

`uv.toml` 放索引（`[[index]]`、`index-strategy`、`prerelease`），`pyproject.toml` 的
`[tool.uv]` 放 `override-dependencies`。这不是随手分的：

- uv 一旦发现 `uv.toml`，pyproject 里的索引组键会被丢掉；
- 反过来，`uv.toml` 里的 `override-dependencies` 会被静默忽略；
- override 必须在任何 `[[...]]` 表之前，否则会并进最后一个 index 表；
- 两个文件并存时 uv 会打印一条警告，说 `[tool.uv]` 的字段被覆盖——这条是错的，
  `check.sh lock` 断言的就是 override 确实生效；
- 那 14 条 override 不能删：缺了它 uv 不报错，只是安静地退回 isaaclab 3.0.0rc1 + isaacsim 6.1.0.0。
