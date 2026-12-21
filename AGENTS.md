# my-zsh 维护指南

## 原则与边界

- **定位**：面向 Linux 服务器（Debian/Ubuntu、RHEL 系、Alpine；`x86_64`、`arm64`）的原生 Zsh 配置与 POSIX `sh` 单文件安装器。
- **做减法**：不引入 Oh My Zsh/Zim 等框架或额外插件管理器，不依赖 Python/Node.js。保留现有提示符外观、颜色、图标、别名和键位习惯。
- **离线可用**：启动阶段不联网、不启后台更新任务；断网、插件或工具缺失时仍须能正常登录、使用基础命令和浏览历史。
- **单一数据源**：工具清单只维护在 `install.sh` 的 `tools()`（`@tag` 含 `v`，`@version` 去 `v`）；插件清单只维护在 `config/plugins.zsh` 顶部的 `zplugins`（须位于 `[[ -o interactive ]] || return 0` 之前，安装器用非交互 `zsh -fc` 读取）。
- **语法与格式**：UTF-8、LF、2 空格缩进。`install.sh` 严格使用 POSIX `sh`（禁用 Bash 数组、`[[ ... ]]`、进程替换）；运行时配置可使用原生 Zsh。
- **数据安全**：不保留临时测试脚本或 `tests/` 目录；测试使用临时 XDG 目录或一次性容器，不覆盖或清空用户 `~/.zshenv`、`local.zsh`、真实历史与缓存；尊重 `XDG_*`、`ZDOTDIR` 与含空格路径。

## 启动、交互与缓存

- `.zshenv` 影响非交互命令：保持静默、不读终端，不要全局导出 `DEBIAN_FRONTEND=noninteractive`（仅用于 `apt-get`）。
- `.zprofile` 不可删：Alpine 等系统登录脚本会在 `.zshenv` 之后重置 `PATH`。
- `.zshrc` 顺序依赖：`compinit` 早于 `compdef`（`aliases.zsh` 的 `eza`、`docker`/`kubectl` 按需补全）；`plugins.zsh` 早于 `bindings.zsh`（上下键依赖 `history-substring-search` widgets）；`local.zsh` 放最后。
- `fzf --zsh` 仅在 `[[ -t 0 && -o zle ]]` 时加载（无终端运行 `zsh -ic` 会报 `can't change option: zle`）。
- 已定交互细节：`HISTSIZE`/`SAVEHIST=50000`；`Ctrl+U` 保持整行删除；`KEYTIMEOUT=3`（仅单机异常在 `local.zsh` 覆盖为 `15`）；Tab 多候选进入 `menuselect`，`Esc`/`Ctrl+G` 仅在 `menuselect` 局部绑定（**禁止全局重绑 `Esc`**，否则破坏方向键与 `Alt+C`）；保留 `FAST_HIGHLIGHT_STYLES[path-to-dir]` 覆盖以去掉 `cd ..` 中 `..` 的下划线。
- 补全与初始化缓存：保留 `compinit -i`（禁止改为 `-u`），通过 `.paths` 追踪 `fpath` 变化；`_myzsh_init` 校验路径与 `inode`/`ctime`（工具替换可能保留旧 mtime）；`MYZSH_OS` 仅在建缓存时求值（避免每次重绘调用 `lsb_release`），主题无 `right_format` 时清空 `RPROMPT`，不可缓存动态提示符。
- 插件初始化：`fast-syntax-highlighting` 在 `secondary_theme.zsh` 缺失时会尝试联网下载，保留从插件 `share/free_theme.zsh` 复制的离线初始化逻辑；自动建议保留历史优先、补全兜底与 `ZSH_AUTOSUGGEST_MANUAL_REBIND=1`。

## 安装与更新

- 管理命令保留 `myzsh check`、`version`、`reload`、`update [tools|plugins]` 及兼容别名 `zplugin-sync`、`zplugin-update`；`reload` 用 `exec zsh` 避免重复 `source` 叠加钩子；局部更新不越界升级其他组件。
- `GH_PROXY` 必须同时覆盖版本查询（API 优先、跳转兜底）、归档下载与 Git 克隆；按既定选择不做下载哈希校验，不自动切换到未指定镜像。
- 候选内容在临时目录准备并通过 `env -i` 隔离启动验证后，才经 `publish()` 替换目标文件，异常由 `cleanup()` 逆序回滚并保留失败退出码；`--check` 在加锁前返回；兼容旧 `$ZDOTDIR/plugins` 目录。
- `stage_update()` 仅接受干净工作区与预期 `REPO_SLUG` 的快进更新；遇到脏工作区、远端不一致或残留锁时保留现场排查（先查 PID 与进程），不强推、不硬重置、不直接删锁。

## 验证

静态检查：

```sh
git diff --check
sh -n install.sh
for f in .zshenv .zprofile .zshrc config/*.zsh; do zsh -fn "$f" || exit 1; done
shellcheck install.sh
```

容器安装验证（只读挂载本地源码，避免测到远端版本或污染宿主机）：

```sh
docker run --rm --mount "type=bind,src=$PWD,dst=/source,readonly" \
  -e TERM=xterm-256color debian:bookworm-slim sh -ec '
    mkdir /src && cd /source
    cp -R .zshenv .zprofile .zshrc config themes install.sh /src/
    cd /src && sh ./install.sh && sh ./install.sh && zsh -lic "myzsh check"
  '
```

按改动补充验证：`zsh -c` / `zsh -ic` / `zsh -il` 加载路径、空缓存断网启动、真实终端或 tmux 下的 `Tab`/`Shift+Tab`/`Esc`/`Alt+C`，以及 Alpine `arm64` 的 `eza`（`libgit2`/`libgcc`）分支。
