#!/bin/sh
# my-zsh lifecycle: install (default), update, check, version and uninstall.
set -eu

REPO_SLUG=${REPO_SLUG:-zzwsec/my-zsh}
PROXY="${GH_PROXY:+${GH_PROXY%/}/}"
GITHUB="${PROXY}https://github.com"
CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
STATE_HOME="${XDG_STATE_HOME:-$HOME/.local/state}"
CACHE_HOME="${XDG_CACHE_HOME:-$HOME/.cache}"
TARGET="$CONFIG_HOME/zsh"
PLUGINS="$DATA_HOME/zsh/plugins"
BIN="$HOME/.local/bin"
# shellcheck disable=SC2016
HOOK_EXPORT='export ZDOTDIR="${XDG_CONFIG_HOME:-$HOME/.config}/zsh"'
# shellcheck disable=SC2016
HOOK_SOURCE='[[ -r $ZDOTDIR/.zshenv ]] && source "$ZDOTDIR/.zshenv"'
export GIT_TERMINAL_PROMPT=0

scope=all
update=0
work=
sudo_cmd=
[ "$(id -u)" -eq 0 ] || sudo_cmd=sudo

usage() {
  cat <<'EOF'
usage: setup.sh [--update] [--tools | --plugins]
       setup.sh --check | --version | --uninstall
EOF
}

die()      { echo "error: $*" >&2; exit 1; }
has()      { command -v "$1" >/dev/null 2>&1; }
download() { curl -fsSL --retry 2 --connect-timeout 10 --max-time 180 "$@"; }
cleanup()  { [ -z "$work" ] || rm -rf "$work"; }

install_deps() {
  missing=0
  for cmd in zsh git curl tar gzip find install; do
    has "$cmd" || missing=1
  done
  has usermod || has chsh || missing=1
  if has apk && [ "$arch" = aarch64 ]; then
    apk info -e libgit2 libgcc >/dev/null || missing=1
  fi
  if has dnf; then
    has clear || missing=1
  fi
  [ "$missing" -eq 1 ] || return 0

  [ -z "$sudo_cmd" ] || has sudo || die "root or sudo is required"
  if has apk; then
    set -- git curl ca-certificates zsh shadow
    [ "$arch" != aarch64 ] || set -- "$@" libgit2 libgcc
    $sudo_cmd apk add --no-cache --quiet "$@"
  elif has dnf; then
    set -- ca-certificates tar gzip findutils zsh shadow-utils ncurses
    has git  || set -- "$@" git-core
    has curl || set -- "$@" curl
    $sudo_cmd dnf install -y --quiet --setopt=install_weak_deps=False "$@"
  elif has apt-get; then
    $sudo_cmd apt-get update -qq
    $sudo_cmd env DEBIAN_FRONTEND=noninteractive apt-get install -y -qq \
      --no-install-recommends git curl ca-certificates tar gzip findutils zsh passwd
  else
    die "need apt-get, dnf or apk"
  fi
}

sync_config() {
  repo=$TARGET
  case $0 in */*|setup.sh)
    here=$(CDPATH='' cd -P "$(dirname "$0")" && pwd)
    [ -f "$here/.zshrc" ] && [ -f "$here/config/plugins.zsh" ] && repo=$here ;;
  esac
  [ "$scope" = all ] || return 0

  if [ ! -e "$TARGET" ] && [ ! -L "$TARGET" ]; then
    mkdir -p "$CONFIG_HOME"
    if [ "$repo" = "$TARGET" ]; then
      git clone -q --depth=1 "$GITHUB/$REPO_SLUG" "$TARGET"
    else
      ln -s "$repo" "$TARGET"
    fi
  elif [ "$(CDPATH='' cd -P "$TARGET" && pwd)" != "$(CDPATH='' cd -P "$repo" && pwd)" ]; then
    die "existing configuration at $TARGET; move it first"
  elif [ "$update" -eq 1 ] && [ -e "$repo/.git" ]; then
    [ -z "$(git -C "$repo" status --porcelain)" ] || die "commit or stash changes in $repo first"
    branch=$(git -C "$repo" symbolic-ref --short HEAD)
    git -C "$repo" pull --ff-only -q "$GITHUB/$REPO_SLUG" "$branch"
  fi
}

release_tag() {
  tag=
  if [ -n "$PROXY" ] && json=$(download "${PROXY}https://api.github.com/repos/$1/releases/latest"); then
    tag=$(printf '%s\n' "$json" | grep -Eo '"tag_name"[[:space:]]*:[[:space:]]*"[^"]+"' | head -n 1 | cut -d '"' -f4)
  fi
  if [ -z "$tag" ]; then
    url=$(download -I -o /dev/null -w '%{url_effective}' "$GITHUB/$1/releases/latest") || return 1
    case $url in */releases/tag/*) tag=${url##*/} ;; *) return 1 ;; esac
  fi
  case $tag in ''|*[!a-zA-Z0-9._-]*) return 1 ;; esac
  printf '%s\n' "$tag"
}

tool_version() {
  ver=$("$1" --version 2>/dev/null | grep -Eo '[0-9]+\.[0-9]+(\.[0-9]+)?' | head -n 1) || return 1
  [ -n "$ver" ] && printf '%s\n' "$ver"
}

tool_table() {
  target="$arch-unknown-linux-musl"
  eza="eza-community/eza eza_$target"
  if [ "$arch" != x86_64 ]; then
    if has apk; then eza="apk eza"; else eza="eza-community/eza eza_${arch}-unknown-linux-gnu"; fi
  fi
  cat <<EOF
starship starship/starship  starship-$target
zoxide   ajeetdsouza/zoxide zoxide-@version-$target
fzf      junegunn/fzf       fzf-@version-linux_$go_arch
bat      sharkdp/bat        bat-@tag-$target
fd       sharkdp/fd         fd-@tag-$target
rg       BurntSushi/ripgrep ripgrep-@tag-$target
eza      $eza
EOF
}

install_tool() {
  bin=$1 slug=$2 asset=$3
  current=$(tool_version "$bin") || current=
  [ "$update" -eq 1 ] || [ -z "$current" ] || return 0

  if [ "$slug" = apk ]; then
    expected=$(apk --no-cache policy eza | sed -n 's/^  \([0-9.]*\)-r[0-9]*:$/\1/p' | head -n 1)
  else
    tag=$(release_tag "$slug") || die "cannot resolve version of $bin"
    expected=${tag#v}
  fi
  [ -z "$current" ] || [ "$current" != "$expected" ] || return 0

  dir=$work/$bin
  mkdir -p "$dir" "$BIN"
  if [ "$slug" = apk ]; then
    apk fetch --no-cache --no-progress -o "$dir" eza
    tar -xzf "$dir"/eza-*.apk -C "$dir" usr/bin/eza
  else
    asset=$(printf '%s' "$asset" | sed "s/@tag/$tag/g; s/@version/$expected/g")
    printf '%-12s %s\n' "downloading" "$bin $expected"
    download "$GITHUB/$slug/releases/download/$tag/$asset.tar.gz" -o "$dir/pkg.tgz"
    tar -xzf "$dir/pkg.tgz" -C "$dir"
  fi
  file=$(find "$dir" -type f -name "$bin" | head -n 1)
  [ -n "$file" ] || die "missing executable: $bin"
  tmp="$BIN/.$bin.$$"
  install -m 755 "$file" "$tmp"
  tool_version "$tmp" >/dev/null || { rm -f "$tmp"; die "cannot run $bin"; }
  mv -f "$tmp" "$BIN/$bin"
}

sync_tools() {
  pids=
  failed=0
  names=
  while read -r bin slug asset; do
    names="${names:+$names, }$bin"
    case $scope in
      check)   tool_version "$bin" >/dev/null || { printf '%-10s missing: %s\n' "tools" "$bin" >&2; failed=1; } ;;
      version) ver=$(tool_version "$bin") && printf '%-10s %s\n' "$bin" "$ver" || : ;;
      *)       install_tool "$bin" "$slug" "$asset" & pids="$pids $!" ;;
    esac
  done <<EOF
$(tool_table)
EOF
  for pid in $pids; do wait "$pid" || failed=1; done
  [ "$failed" -eq 0 ] || die "tool check or installation failed"
  [ "$scope" != check ] || printf '%-10s ok (%s)\n' "tools" "$names"
}

plugin_list() {
  awk '/^zplugins=\(/ { on = 1; next } on && /^\)/ { exit } on { print $1 }' "$repo/config/plugins.zsh"
}

sync_plugins() {
  mkdir -p "$PLUGINS"
  for slug in $(plugin_list); do
    dir="$PLUGINS/${slug##*/}"
    if [ -s "$dir/${slug##*/}.plugin.zsh" ]; then
      if [ "$update" -eq 1 ] && [ -d "$dir/.git" ]; then
        git -C "$dir" fetch -q --depth=1 "$GITHUB/$slug" HEAD
        git -C "$dir" reset -q --hard FETCH_HEAD
      fi
    else
      rm -rf "$dir"
      git clone -q --depth=1 "$GITHUB/$slug" "$dir"
    fi
  done
}

add_zshenv_hook() {
  grep -qxF "$HOOK_SOURCE" "$HOME/.zshenv" 2>/dev/null && return 0
  [ ! -L "$HOME/.zshenv" ] || die "add the startup hook to your linked ~/.zshenv manually"
  printf '\n%s\n%s\n' "$HOOK_EXPORT" "$HOOK_SOURCE" >> "$HOME/.zshenv"
}

remove_zshenv_hook() {
  [ -f "$HOME/.zshenv" ] && [ ! -L "$HOME/.zshenv" ] || return 0
  rest=$(grep -vxF -e "$HOOK_EXPORT" -e "$HOOK_SOURCE" "$HOME/.zshenv" || :)
  if [ -n "$(printf '%s' "$rest" | tr -d '[:space:]')" ]; then
    printf '%s\n' "$rest" > "$HOME/.zshenv"
  else
    rm -f "$HOME/.zshenv"
  fi
}

set_login_shell() {
  shell_bin=$1
  user=$(id -un)
  [ "$(getent passwd "$user" | cut -d: -f7)" != "$shell_bin" ] || return 0
  if [ -n "$sudo_cmd" ] && ! has sudo; then
    echo "warn: set your login shell to $shell_bin manually" >&2
    return 0
  fi
  [ ! -f /etc/shells ] || grep -qxF "$shell_bin" /etc/shells ||
    echo "$shell_bin" | $sudo_cmd tee -a /etc/shells >/dev/null
  if { has usermod && $sudo_cmd usermod -s "$shell_bin" "$user"; } ||
     { has chsh && $sudo_cmd chsh -s "$shell_bin" "$user"; }; then
    return 0
  fi
  echo "warn: set your login shell to $shell_bin manually" >&2
}

uninstall() {
  if [ -x /bin/bash ]; then
    shell_bin=/bin/bash
  else
    shell_bin=$(command -v bash || command -v sh)
  fi
  remove_zshenv_hook
  while read -r bin _; do
    rm -f "$BIN/$bin"
  done <<EOF
$(tool_table)
EOF
  rmdir "$BIN" 2>/dev/null || :
  rm -rf "$TARGET" "$DATA_HOME/zsh" "$STATE_HOME/zsh" "$CACHE_HOME/zsh" "$CACHE_HOME/fsh"
  set_login_shell "$shell_bin"
  echo "Uninstalled. Run 'exec ${shell_bin##*/}' or log in again."
}

main() {
  for arg in "$@"; do
    case $arg in
      -u|--update) update=1 ;;
      --tools|--plugins|--check|--version|--uninstall)
        [ "$scope" = all ] || die "specify one scope"
        scope=${arg#--} ;;
      -h|--help) usage; return 0 ;;
      *) usage >&2; die "unknown option: $arg" ;;
    esac
  done
  case $(uname -m) in
    x86_64|amd64)  arch=x86_64;  go_arch=amd64 ;;
    aarch64|arm64) arch=aarch64; go_arch=arm64 ;;
    *) die "unsupported architecture: $(uname -m)" ;;
  esac
  PATH="$BIN:$PATH:/usr/sbin:/sbin"

  case $scope in
    check|version) sync_tools; return ;;
    uninstall)     uninstall;  return ;;
  esac

  trap cleanup EXIT
  trap 'exit 1' HUP INT TERM
  work=$(mktemp -d "${TMPDIR:-/tmp}/myzsh.XXXXXXXX")
  [ "$scope" != all ]    || install_deps
  sync_config
  [ "$scope" = plugins ] || sync_tools
  [ "$scope" = tools ]   || sync_plugins
  if [ "$scope" = all ]; then
    add_zshenv_hook
    set_login_shell "$(command -v zsh)"
  fi
  echo "Done. Run 'exec zsh' or log in again."
}

main "$@" </dev/null
