# my-zsh

面向 Linux 服务器的模块化 Zsh 配置，遵循 XDG 目录规范。

启动时只加载本地配置和插件，不发起联网请求。`setup.sh` 通过系统包管理器补齐基础依赖，再并行从 GitHub Releases 获取 `starship`、`zoxide`、`fzf`、`eza`、`bat`、`fd` 和 `rg`（Alpine arm64 的 `eza` 由系统源提供）。

## 支持环境

- **系统**：Debian / Ubuntu、RHEL / Rocky / AlmaLinux / CentOS / Fedora、Alpine
- **架构**：`x86_64`、`arm64`

## 目录结构

```text
.
├── .zshenv                 # XDG 路径、Locale 兜底、默认编辑器、man 高亮
├── .zprofile               # 登录时恢复 ~/.local/bin 路径
├── .zshrc                  # 启动主入口（历史、缓存加载器与模块编排）
├── setup.sh                # 安装（默认）、更新、检测与卸载合一脚本
├── config/
│   ├── completion.zsh      # Tab 两段式补全、大小写匹配与空行防误触
│   ├── fzf.zsh             # fzf 搜索参数、bat 预览与补全集成
│   ├── aliases.zsh         # 常用命令别名
│   ├── plugins.zsh         # 插件加载与 myzsh 管理命令
│   └── bindings.zsh        # Emacs 快捷键与补全菜单按键
└── themes/
    └── starship.toml       # Starship 提示符主题
```

## 安装、更新与卸载

以目标用户运行，首次补齐系统依赖或修改默认登录 Shell 时需要 `root` 或 `sudo`。以下在线安装命令适用于 Bash 和 Zsh：

```bash
sh <(curl -fsSL https://raw.githubusercontent.com/zzwsec/my-zsh/main/setup.sh)
```

通过代理安装：

```bash
export GH_PROXY=https://ghfast.top && sh <(curl -fsSL "$GH_PROXY/https://raw.githubusercontent.com/zzwsec/my-zsh/main/setup.sh")
```

已有本地仓库时，在仓库根目录运行 `sh ./setup.sh`，脚本会将 `~/.config/zsh` 软链到当前仓库。安装后重新登录或执行 `exec zsh`。

卸载执行 `myzsh uninstall` 或 `sh ~/.config/zsh/setup.sh --uninstall`：清理 `~/.zshenv` 引导（保留用户其余配置）、已安装工具与 XDG 数据/缓存目录，并将登录 Shell 改回 `bash`（不存在时改回 `sh`）。软链安装的本地源码仓库不会被删除。

## 日常管理

| 命令 | 用途 |
| --- | --- |
| `myzsh check` | 检查当前会话的插件与全部二进制工具状态 |
| `myzsh version` | 对齐列出配置版本、Zsh 版本与各工具版本 |
| `myzsh update` | 更新配置仓库、工具和插件，等同于 `setup.sh --update` |
| `myzsh update tools` | 只更新二进制工具 |
| `myzsh update plugins` | 只更新第三方插件 |
| `myzsh reload` | 用新的 Zsh 进程重载配置 |
| `myzsh uninstall` | 卸载并恢复登录 Shell，等同于 `setup.sh --uninstall` |

使用代理更新时，在命令前加上 `GH_PROXY=你的代理地址`。配置仓库需保持工作区干净，且只接受快进更新。

数据统一按 XDG 目录存放：
- `~/.config/zsh`：配置目录（单机私有配置写在 `local.zsh`，不纳入 Git 跟踪）
- `~/.local/bin`：CLI 工具二进制
- `~/.local/share/zsh/plugins`：第三方插件（`zsh-autosuggestions`、`fast-syntax-highlighting`、`zsh-history-substring-search`）
- `~/.local/state/zsh/history`：命令历史（内存与文件上限各 5 万条）
- `~/.cache/zsh`：补全与 `zoxide` / `fzf` / `starship` 初始化缓存（工具或配置更新后自动刷新）

> 终端客户端建议使用 Nerd Font 字体（如 `JetBrainsMono Nerd Font`）以正常显示图标。

## 快捷键

| 快捷键 | 说明 |
| --- | --- |
| `Ctrl + A` / `E` | 行首 / 行尾 |
| `Ctrl + U` / `K` / `W` | 删除整行 / 删至行尾 / 删除前一个词 |
| `Home` / `End` / `Delete` | 行首 / 行尾 / 删除光标处字符 |
| `Ctrl + ←` / `→` | 按词左右移动 |
| `↑` / `↓` | 按当前输入子串检索历史（插件缺失时退回原生历史） |
| `Tab` / `Shift + Tab` | 补全公共前缀并列出候选，再按进入菜单向后 / 向前选择 |
| `Esc` / `Ctrl + G` | 取消菜单选择，恢复进入菜单前的输入 |
| `Ctrl + _` | 撤销上一次编辑，包括已插入的单个补全 |
| `Ctrl + R` | `fzf` 搜索历史命令 |
| `Ctrl + T` | `fzf` 查找文件并右侧预览 |
| `Alt + C` | `fzf` 查找并切换子目录 |

若远程连接中方向键或 `Alt` 组合键偶发失效，可在 `~/.config/zsh/local.zsh` 中设置 `KEYTIMEOUT=15`。

## 常用别名

- `ls` / `l` / `ll` / `tree`：`eza` 文件列表（`ll` 含隐藏文件、Git 状态与完整时间戳，缺失时回退到 `ls`）
- `cat`：`bat --paging=never`
- `yy <file>`：过滤 `#` 注释与空行
- `pp <file>`：过滤 `;` 注释与空行
- `glog` / `gadog`：Git 日志 / 分支树
