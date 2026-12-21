# my-zsh

面向 Linux 服务器的模块化 Zsh 配置，遵循 XDG 目录规范。

启动阶段仅加载本地配置与插件，不发起网络请求。安装器通过系统包管理器补齐基础依赖，并从 GitHub Releases 获取 `starship`、`zoxide`、`fzf`、`eza`、`bat`、`fd` 和 `rg`（Alpine arm64 的 `eza` 由 community 仓库提供）。

## 支持环境

- **系统**：Debian / Ubuntu、RHEL / Rocky / AlmaLinux / CentOS / Fedora、Alpine
- **架构**：`x86_64`、`arm64`

## 目录结构

```text
.
├── .zshenv                 # 环境变量、PATH、默认编辑器、man 高亮
├── .zprofile               # 登录时恢复用户工具路径
├── .zshrc                  # 历史记录、补全、工具初始化与模块加载
├── install.sh              # 安装与更新脚本
├── config/
│   ├── aliases.zsh         # 命令别名
│   ├── bindings.zsh        # 快捷键绑定
│   ├── fzf.zsh             # fzf 搜索与预览配置
│   └── plugins.zsh         # 插件加载与 myzsh 命令
└── themes/starship.toml    # Starship 提示符配置
```

## 安装

以目标用户运行（安装系统依赖与切换默认 Shell 时需要 root 或 sudo 权限）。在线安装命令需在 Bash 或 Zsh 下执行：

```bash
sh <(curl -fsSL https://raw.githubusercontent.com/zzwsec/my-zsh/main/install.sh)
```

通过 GitHub 代理安装：

```bash
export GH_PROXY=https://ghfast.top && sh <(curl -fsSL "$GH_PROXY/https://raw.githubusercontent.com/zzwsec/my-zsh/main/install.sh")
```

已有本地仓库时，在仓库根目录执行 `sh ./install.sh`，安装器会将 `~/.config/zsh` 链接到当前仓库（若目标目录已存在其他配置，需先手动移走）。安装完成后重新登录或执行 `exec zsh` 生效。

> 终端客户端需使用 Nerd Font 字体（如 `JetBrainsMono Nerd Font`）以正常显示图标。

## 日常管理

| 命令 | 说明 |
| --- | --- |
| `myzsh check` | 检查工具、插件、补全、历史和缓存状态 |
| `myzsh version` | 查看配置版本及已记录的工具版本 |
| `myzsh update` | 更新配置仓库、工具与插件（等价于 `install.sh --update`） |
| `myzsh update tools` | 仅更新 CLI 工具 |
| `myzsh update plugins` | 仅更新 Zsh 插件 |
| `myzsh reload` | 启动新的 Zsh 会话重载配置 |

重复执行 `install.sh` 会跳过可用工具，仅补齐或修复缺失、损坏的组件；`myzsh update` 会对比版本与插件提交并升级。配置仓库更新要求工作区干净，且仅接受来自上游仓库的快进（fast-forward）更新。

通过代理更新（代理需支持 Git 克隆、Raw 文件与 Releases 下载，系统依赖仍走发行版软件源）：

```bash
GH_PROXY=https://ghfast.top myzsh update
```

安装与更新过程会先在临时目录完成版本探测、语法检查与隔离启动测试，全部通过后再替换目标文件，替换失败时自动回滚。

## 数据目录

默认遵循 XDG 规范（可通过对应环境变量调整）：

- **配置目录**：`~/.config/zsh`
- **CLI 工具**：`~/.local/bin`
- **Zsh 插件**：`~/.local/share/zsh/plugins`（首次同步会复用旧配置目录中的插件）
- **历史与状态**：`~/.local/state/zsh`（历史上限为内存与文件各 50,000 条）
- **缓存目录**：`~/.cache/zsh`（含按主机和 Zsh 版本隔离的补全缓存，以及工具初始化脚本缓存，工具更新后自动刷新）

## 快捷键

| 快捷键 | 说明 |
| --- | --- |
| `Ctrl + A` / `E` | 行首 / 行尾 |
| `Ctrl + U` / `K` / `W` | 删除整行 / 删至行尾 / 删除前一个词 |
| `Home` / `End` / `Delete` | 行首 / 行尾 / 删除光标处字符 |
| `Ctrl + ←` / `→` | 按词左右移动 |
| `↑` / `↓` | 按当前输入检索历史（插件缺失时退回常规历史浏览） |
| `Tab` / `Shift + Tab` | 打开补全菜单，切换到下一项 / 上一项 |
| `Esc` / `Ctrl + G` | 退出补全菜单并恢复输入 |
| `Ctrl + _` | 撤销上一次编辑（含单候选自动补全） |
| `Ctrl + R` | `fzf` 搜索历史命令 |
| `Ctrl + T` | `fzf` 查找文件并右侧预览 |
| `Alt + C` | `fzf` 查找并切换子目录 |

## 别名与常用命令

- `ls` / `l` / `ll` / `tree`：`eza` 文件列表（`ll` 含隐藏文件、Git 状态与完整时间戳；无 `eza` 时降级为 `ls`）
- `cat`：`bat --paging=never`
- `yy <file>`：过滤 `#` 注释与空行
- `pp <file>`：过滤 `;` 注释与空行
- `glog` / `gadog`：Git 日志 / 分支树
- `zplugin-sync`：补齐缺失的插件
- `zplugin-update`：更新清单中的插件（等价于 `myzsh update plugins`）

插件同步或更新后执行 `myzsh reload` 或 `exec zsh` 加载生效。

## 本机私有配置

单机特有的环境变量或别名可写入 `~/.config/zsh/local.zsh`。高延迟网络下若方向键或 `Alt` 组合键偶尔失效，可在该文件设置 `KEYTIMEOUT=15`（150ms，默认 30ms）。
