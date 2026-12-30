# my-zsh 维护指南

适用于整个仓库。用户明确提出的新要求优先于本文记录的默认偏好。

## 维护目标与设计原则

面向个人长期使用的 Linux 服务器 Zsh 配置。每个文件职责单一、短小易读、纵向对齐，全部遵循标准 XDG 目录，不留旧路径或废弃命令的兼容层。

1. **登录与离线可靠**：启动不联网、不启后台更新。工具或插件缺失时仍保留基础 Shell、别名回退与原生历史浏览。
2. **区分成本阶段**：安装/更新才做联网和探测；每次打开终端走本地缓存；每次敲命令只动态渲染路径、Git 状态和退出码。
3. **结构清晰直白**：Shell 统一两空格缩进、UTF-8 与 LF 换行。主入口 `.zshrc` 只负责历史、缓存加载器与模块加载顺序，具体配置按职责放在 `config/*.zsh`；安装、更新、检测与卸载统一由 `setup.sh` 管理，共用同一份工具表与插件清单。
4. **保持既有手感**：保留 Starship 发行版品牌色提示符、命令行语法高亮（`fast-syntax-highlighting`）、`bat` 文件预览高亮、两段式 `Tab` 补全与 Emacs 按键习惯。

## 模块职责与加载顺序

```text
打开终端
  .zshenv → .zprofile（登录时）→ .zshrc（交互时）
  completion.zsh → zoxide → fzf.zsh → aliases.zsh → plugins.zsh → bindings.zsh → starship → local.zsh

setup.sh
  默认 / --update：install_deps → sync_config → sync_tools → sync_plugins → add_zshenv_hook → set_login_shell zsh
  --check / --version：遍历 tool_table 检测或输出对齐版本号
  --uninstall：remove_zshenv_hook → 清理工具与 XDG 目录 → set_login_shell bash（或 sh）
```

| 文件 | 职责与加载约束 |
| --- | --- |
| `.zshenv` / `.zprofile` | XDG 默认路径、`~/.local/bin`（Alpine 登录脚本会重置 `PATH`，需保留 `.zprofile`）；纯 Zsh 多字节探测修复 SSH 转发的缺失 Locale，避免提示符列宽算错导致 `Tab` 重绘重影 |
| `.zshrc` | 35 行启动总入口：历史记录配置、`_myzsh_init` 缓存生成/加载器、按依赖顺序加载各模块与 `local.zsh` |
| `config/completion.zsh` | 必须最先加载（为后续 `zoxide` 和 `aliases.zsh` 提供 `compdef`）；`unsetopt LIST_AMBIGUOUS` + `menu select` 实现两段式 `Tab`；在 `fzf` 之前切到 `bindkey -e` 并注册 `_myzsh_complete`（屏蔽空行 `Tab` 误插 `\t`） |
| `config/fzf.zsh` | `fzf` 界面参数、`fd` 搜索命令、`bat` 预览及交互终端下的 `fzf --zsh` 挂载 |
| `config/aliases.zsh` | `eza` / `bat` / `nvim` 优先别名与通用回退 |
| `config/plugins.zsh` | `zplugins` 清单（每行一个仓库，供 `setup.sh` 直接读取）、离线拷贝 `fast-syntax-highlighting` 主题、自动建议空白忽略规则与 `myzsh` 管理命令 |
| `config/bindings.zsh` | 必须在 `plugins.zsh` 之后加载，以便将上下键绑到 `history-substring-search`；`Esc`/`Ctrl+G` 仅绑在 `menuselect` |
| `themes/starship.toml` | 服务器运维导向提示符，`MYZSH_OS` 在生成缓存时渲染一次以避免每次提示符调用 `lsb_release` |
| `setup.sh` | 单文件 POSIX `sh`；并行下载工具（同目录测通 `--version` 后 `mv -f` 原子覆盖）、同步插件、管理 `~/.zshenv` 引导与默认 Shell；支持 `GH_PROXY` 与 `--uninstall` |

## 修改与验证

修改 Shell 代码后先做静态语法检查：

```sh
git diff --check
sh -n setup.sh
for f in .zshenv .zprofile .zshrc config/*.zsh; do zsh -fn "$f" || exit 1; done
shellcheck setup.sh
```

按改动范围补充实机或一次性容器回归：

- **启动与 Locale**：测试 `zsh -c`、`zsh -ic`（无 TTY）和带伪终端的 `zsh -li`，以及传入未安装 `LANG=zh_CN.UTF-8` 时提示符列宽与 `LANG=C.UTF-8` 回退是否正常。
- **补全与按键**：验证空行 `Tab` 无制表符与乱建议；多候选场景第 1 下 `Tab` 补全公共前缀并列候选、第 2 下进菜单、`Shift+Tab` 反向切换、`Esc` 恢复；检查 `Ctrl+R`、`Ctrl+T`、`Alt+C`、`**<Tab>`、上下键历史检索和命令行语法高亮。
- **安装、更新与卸载**：使用临时 `HOME` / `XDG_*` 目录测试 `setup.sh`、`myzsh check`、`myzsh version`、`--update` 和 `--uninstall`（含保留自定义 `~/.zshenv`、软链源码目录与其他 `~/.local/bin` 工具），不在仓库留下测试脚本或 `tests/` 目录。
