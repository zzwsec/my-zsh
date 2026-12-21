#!/bin/sh
set -eu

REPO_SLUG=${REPO_SLUG:-zzwsec/my-zsh}
PROXY_PREFIX="${GH_PROXY:+${GH_PROXY%/}/}"
GITHUB="${PROXY_PREFIX}https://github.com"
TARGET="${XDG_CONFIG_HOME:-$HOME/.config}/zsh"
PLUGINS="${XDG_DATA_HOME:-$HOME/.local/share}/zsh/plugins"
STATE="${XDG_STATE_HOME:-$HOME/.local/state}/zsh"
BIN="$HOME/.local/bin"
export GIT_TERMINAL_PROMPT=0
scope=all
update=0
sudo_cmd=
[ "$(id -u)" -eq 0 ] || sudo_cmd=sudo

die() { echo "error: $*" >&2; exit 1; }
has() { command -v "$1" >/dev/null 2>&1; }
exists() { [ -e "$1" ] || [ -L "$1" ]; }
download() { curl -fsSL --retry 2 --connect-timeout 10 --max-time 180 "$@"; }

install_deps() {
  if has zsh && has git && has curl && has tar && has gzip && has find && has install &&
     { ! has apk || [ "$arch" != aarch64 ] || apk info -e libgit2 libgcc >/dev/null; } &&
     { ! has dnf || has clear; } && { has usermod || has chsh; }; then
    return 0
  fi
  [ -z "$sudo_cmd" ] || has sudo || die "root or sudo is required"
  if has apk; then
    set -- git curl ca-certificates zsh shadow
    if [ "$arch" = aarch64 ]; then set -- "$@" libgit2 libgcc; fi
    $sudo_cmd apk add --no-cache --quiet "$@"
  elif has dnf; then
    set -- ca-certificates tar gzip findutils zsh shadow-utils ncurses
    has git || set -- "$@" git-core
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

# Stage on the destination filesystem before swapping. Record each old path
# so a later failure can unwind the swaps in reverse order.
publish() {
  dest=$2
  mkdir -p "${dest%/*}"
  slot=$(mktemp -d "${dest%/*}/.myzsh.XXXXXXXX")
  printf '%s\n%s\n' "$slot" "$dest" > "$work/change.$((count + 1))"
  count=$((count + 1))
  mv "$1" "$slot/new"
  if exists "$dest"; then mv "$dest" "$slot/old"; fi
  touch "$slot/ready"
  mv "$slot/new" "$dest"
}

cleanup() {
  result=$?
  trap - EXIT
  trap '' INT TERM HUP
  set +e
  wait
  while [ "$count" -gt 0 ]; do
    { IFS= read -r slot; IFS= read -r dest; } < "$work/change.$count"
    count=$((count - 1))
    if [ "$result" -ne 0 ]; then
      if [ -f "$slot/ready" ] && ! exists "$slot/new"; then
        mv "$dest" "$slot/new" || continue
      fi
      if exists "$slot/old"; then
        mv "$slot/old" "$dest" || { echo "Recover $dest from $slot/old" >&2; continue; }
      fi
    fi
    rm -rf "$slot"
  done
  [ -z "$work" ] || rm -rf "$work"
  rm -f "$STATE/install.lock/pid"
  rmdir "$STATE/install.lock"
  exit "$result"
}

begin() {
  mkdir -p "$STATE"
  mkdir "$STATE/install.lock" 2>/dev/null || die "installation locked: $STATE/install.lock"
  count=0
  work=
  trap cleanup EXIT
  trap 'exit 1' HUP INT TERM
  echo "$$" > "$STATE/install.lock/pid"
  work=$(mktemp -d "${TMPDIR:-/tmp}/myzsh.XXXXXXXX")
  testdir=$work/config/zsh
  staged=$work/data/zsh/plugins
  mkdir -p "$work/bin" "$work/home" "$testdir" "$staged"
}

# Fetch a candidate without touching the live checkout. Merge only after validation.
stage_update() {
  origin=$(git -C "$repo" config --get remote.origin.url)
  case ${origin%.git} in
    "https://github.com/$REPO_SLUG"|"git@github.com:$REPO_SLUG"|*/https://github.com/"$REPO_SLUG") ;;
    *) die "unexpected origin in $repo; check REPO_SLUG before updating" ;;
  esac
  changes=$(git -C "$repo" status --porcelain)
  [ -z "$changes" ] || die "commit or stash changes in $repo first"
  branch=$(git -C "$repo" symbolic-ref --short HEAD)
  before=$(git -C "$repo" rev-parse HEAD)
  remote=$(git ls-remote --exit-code "$GITHUB/$REPO_SLUG" "refs/heads/$branch")
  [ "$before" != "${remote%%[[:space:]]*}" ] || return 0
  candidate=$work/update
  git clone -q --single-branch -b "$branch" "$GITHUB/$REPO_SLUG" "$candidate"
  git -C "$candidate" merge-base --is-ancestor "$before" HEAD || die "not a fast-forward"
  if exists "$candidate/local.zsh"; then die "upstream would replace local.zsh"; fi
}

stage_config() {
  installed=$(CDPATH='' cd -P "$TARGET" 2>/dev/null && pwd) || installed=
  repo=${installed:-$TARGET}
  case $0 in
    */*|install.sh)
      here=$(CDPATH='' cd -P "$(dirname "$0")" && pwd)
      if [ -f "$here/.zshrc" ] && [ -f "$here/config/plugins.zsh" ]; then repo=$here; fi ;;
  esac
  candidate=$repo
  if [ "$scope" = all ]; then
    if ! exists "$TARGET"; then
      if [ "$repo" = "$TARGET" ]; then
        candidate=$work/config-new
        git clone -q --depth=1 "$GITHUB/$REPO_SLUG" "$candidate"
      else
        ln -s "$repo" "$work/config-new"
      fi
    elif [ "$installed" != "$repo" ]; then
      die "existing configuration at $TARGET; move it first"
    fi
    if [ "$update" -eq 1 ] && [ -e "$repo/.git" ]; then stage_update; fi
  fi
  # Exclude local.zsh, private data and the live Git directory.
  for entry in .zshenv .zprofile .zshrc install.sh config themes; do
    cp -R "$candidate/$entry" "$testdir/"
  done
  sh -n "$testdir/install.sh"
  for entry in "$testdir"/.z* "$testdir"/config/*.zsh; do zsh -fn "$entry"; done
}

release_tag() {
  # Some proxies follow GitHub redirects internally, hiding the release tag.
  tag=
  if [ -n "$PROXY_PREFIX" ]; then
    if json=$(download "${PROXY_PREFIX}https://api.github.com/repos/$1/releases/latest"); then
      tag=$(printf '%s\n' "$json" | grep -Eo '"tag_name"[[:space:]]*:[[:space:]]*"[^"]+"' | head -n 1 | cut -d '"' -f4)
    fi
  fi
  if [ -z "$tag" ]; then
    url=$(download -I -o /dev/null -w '%{url_effective}' "$GITHUB/$1/releases/latest") || return 1
    case $url in */releases/tag/*) tag=${url##*/} ;; *) return 1 ;; esac
  fi
  case $tag in ''|*[!a-zA-Z0-9._-]*) return 1 ;; esac
  printf '%s\n' "$tag"
}

# Probe actual binaries, including the shell integration we depend on.
tool_version() {
  output=$("$1" --version 2>/dev/null) || return 1
  case ${1##*/} in
    fzf)
      integration=$("$1" --zsh 2>/dev/null) || return 1
      [ -n "$integration" ] && zsh -fnc "$integration" || return 1 ;;
    starship|zoxide) "$1" init zsh >/dev/null 2>&1 || return 1 ;;
  esac
  version=$(printf '%s\n' "$output" | grep -Eo '[0-9]+\.[0-9]+(\.[0-9]+)?' | head -n 1)
  [ -n "$version" ] || return 1
  printf '%s\n' "$version"
}

stage_tool() {
  bin=$1 repo_slug=$2 asset=$3
  current=$(tool_version "$bin") || current=
  if [ "$update" -eq 0 ] && [ -n "$current" ]; then
    expected=$current
  elif [ "$repo_slug" = apk ]; then
    expected=$(apk --no-cache policy eza | sed -n 's/^  \([0-9.]*\)-r[0-9]*:$/\1/p' | head -n 1)
  else
    tag=$(release_tag "$repo_slug") || die "cannot resolve version of $bin"
    expected=${tag#v}
  fi
  if [ -n "$current" ] && [ "$current" = "$expected" ]; then
    echo "$bin=$current" > "$work/version.$bin"
    return 0
  fi

  dir=$work/$bin
  mkdir "$dir"
  if [ "$repo_slug" = apk ]; then
    apk fetch --no-cache --no-progress -o "$dir" eza
    tar -xzf "$dir"/eza-*.apk -C "$dir" usr/bin/eza
  else
    asset=$(printf '%s' "$asset" | sed "s/@tag/$tag/g; s/@version/$expected/g")
    echo "Downloading $bin $expected"
    download "$GITHUB/$repo_slug/releases/download/$tag/$asset.tar.gz" -o "$dir/archive.tgz"
    tar -xzf "$dir/archive.tgz" -C "$dir"
  fi
  file=$(find "$dir" -type f -name "$bin" | head -n 1)
  [ -n "$file" ] || die "missing executable: $bin"
  install -m 755 "$file" "$work/bin/$bin"
  actual=$(tool_version "$work/bin/$bin") || die "cannot run $bin"
  [ -z "$expected" ] || [ "$actual" = "$expected" ] || die "unexpected $bin version: $actual"
  echo "$bin=$actual" > "$work/version.$bin"
}

# A single list drives installation, updates and offline diagnostics.
tool() {
  if [ "$scope" = check ]; then
    tool_version "$1" >/dev/null || { echo "Unavailable: $1" >&2; failed=1; }
  else
    stage_tool "$@" &
    pids="$pids $!"
  fi
}

tools() {
  pids=
  failed=0
  target="$arch-unknown-linux-musl"
  tool starship starship/starship "starship-$target"
  tool zoxide ajeetdsouza/zoxide "zoxide-@version-$target"
  tool fzf junegunn/fzf "fzf-@version-linux_$go_arch"
  tool bat sharkdp/bat "bat-@tag-$target"
  tool fd sharkdp/fd "fd-@tag-$target"
  tool rg BurntSushi/ripgrep "ripgrep-@tag-$target"
  if [ "$arch" = x86_64 ]; then
    tool eza eza-community/eza "eza_$target"
  elif has apk; then
    tool eza apk eza
  else
    tool eza eza-community/eza "eza_${arch}-unknown-linux-gnu"
  fi
  for pid in $pids; do wait "$pid" || failed=1; done
  [ "$failed" -eq 0 ] || die "tool validation failed"
  if [ "$scope" != check ]; then cat "$work"/version.* > "$work/versions"; fi
}

plugin_ready() {
  entry="$1/${2##*/}.plugin.zsh"
  [ -s "$entry" ] && zsh -fn "$entry" || return 1
  if [ -d "$1/.git" ]; then git -C "$1" diff --quiet HEAD || return 1; fi
  if [ "$scope" = tools ] || [ "$update" -eq 0 ]; then return 0; fi
  [ -d "$1/.git" ] || return 1
  latest=$(git ls-remote --exit-code "$GITHUB/$2" HEAD) || die "cannot check $2"
  [ "$(git -C "$1" rev-parse HEAD)" = "${latest%%[[:space:]]*}" ]
}

stage_plugins() {
  zsh -fc 'source "$1/config/plugins.zsh" && print -rl -- $zplugins' zsh "$testdir" > "$work/plugins"
  while read -r slug; do
    [ -n "$slug" ] || continue
    name=${slug##*/}
    old=$PLUGINS/$name
    [ -d "$old" ] || old=$repo/plugins/$name
    if plugin_ready "$old" "$slug"; then
      cp -R "$old/." "$staged/$name"
      if [ "$old" = "$PLUGINS/$name" ] || [ "$scope" = tools ]; then continue; fi
    else
      [ "$scope" != tools ] || die "repair plugins with zplugin-sync first"
      git clone -q --depth=1 "$GITHUB/$slug" "$staged/$name"
    fi
    echo "$name" >> "$work/changed"
  done < "$work/plugins"
}

validate() {
  # Tool workers already checked the binaries. Probe the shell in isolation.
  # shellcheck disable=SC2016
  env -i HOME="$work/home" PATH="$work/bin:$PATH" TERM=xterm-256color \
    ZDOTDIR="$testdir" XDG_CONFIG_HOME="$work/config" XDG_DATA_HOME="$work/data" \
    zsh -ic '_myzsh_check || exit 1; if [[ $1 != plugins ]]; then starship prompt >/dev/null; fi' \
    zsh "$scope" 2>"$work/errors" && [ ! -s "$work/errors" ] && return 0
  cat "$work/errors" >&2
  die "Zsh validation failed"
}

apply_changes() {
  for file in "$work/bin/"*; do
    [ -f "$file" ] || continue
    publish "$file" "$BIN/${file##*/}"
  done
  if [ -f "$work/versions" ] && [ "$(cat "$work/versions")" != "$(cat "$STATE/versions" 2>/dev/null || :)" ]; then
    publish "$work/versions" "$STATE/versions"
  fi
  if [ -f "$work/changed" ]; then
    while read -r name; do publish "$staged/$name" "$PLUGINS/$name"; done < "$work/changed"
  fi
  [ "$scope" = all ] || return 0
  setup_zshenv
  if exists "$work/config-new"; then publish "$work/config-new" "$TARGET"; fi
  if [ -d "$work/update" ]; then
    [ "$(git -C "$repo" rev-parse HEAD)" = "$before" ] || die "repository changed during validation"
    git -C "$repo" fetch -q "$candidate" HEAD
    git -C "$repo" merge -q --ff-only --no-overwrite-ignore FETCH_HEAD
  fi
}

setup_zshenv() {
  # shellcheck disable=SC2016
  grep -qsF 'source "$ZDOTDIR/.zshenv"' "$HOME/.zshenv" && return 0
  [ ! -L "$HOME/.zshenv" ] || die "add the startup hook to your linked ~/.zshenv manually"
  if [ -f "$HOME/.zshenv" ]; then
    cp -p "$HOME/.zshenv" "$work/hook"
  fi
  cat >> "$work/hook" <<'EOF'

export ZDOTDIR="${XDG_CONFIG_HOME:-$HOME/.config}/zsh"
[[ -r $ZDOTDIR/.zshenv ]] && source "$ZDOTDIR/.zshenv"
EOF
  zsh -fn "$work/hook"
  publish "$work/hook" "$HOME/.zshenv"
}

set_default_shell() {
  zsh_bin=$(command -v zsh)
  user=$(id -un)
  current=$(getent passwd "$user" | cut -d: -f7)
  [ "$current" = "$zsh_bin" ] && return 0
  [ -z "$sudo_cmd" ] || has sudo || { echo "warn: set your login shell to $zsh_bin manually" >&2; return 0; }
  if [ -f /etc/shells ] && ! grep -qxF "$zsh_bin" /etc/shells; then
    echo "$zsh_bin" | $sudo_cmd tee -a /etc/shells >/dev/null
  fi
  $sudo_cmd usermod -s "$zsh_bin" "$user" || $sudo_cmd chsh -s "$zsh_bin" "$user" \
    || echo "warn: set your login shell to $zsh_bin manually" >&2
}

main() {
  for arg in "$@"; do
    case $arg in
      -u|--update) update=1 ;;
      --tools|--plugins|--check)
        [ "$scope" = all ] || die "specify one scope"
        scope=${arg#--} ;;
      *) die "unknown option: $arg" ;;
    esac
  done
  case $(uname -m) in
    x86_64|amd64) arch=x86_64; go_arch=amd64 ;;
    aarch64|arm64) arch=aarch64; go_arch=arm64 ;;
    *) die "unsupported architecture: $(uname -m)" ;;
  esac
  if [ "$scope" = check ]; then tools; return; fi

  PATH="$BIN:$PATH"
  begin
  if [ "$scope" = all ]; then install_deps; fi
  stage_config
  if [ "$scope" != plugins ]; then tools; fi
  stage_plugins
  validate
  apply_changes
  if [ "$scope" = all ]; then set_default_shell; fi
  echo "Done. Run 'exec zsh' or log in again."
}

main "$@" </dev/null
