# History and interactive behavior
HISTFILE="$XDG_STATE_HOME/zsh/history"
HISTSIZE=50000
SAVEHIST=$HISTSIZE
setopt SHARE_HISTORY EXTENDED_HISTORY HIST_IGNORE_ALL_DUPS HIST_IGNORE_SPACE
setopt HIST_FIND_NO_DUPS HIST_SAVE_NO_DUPS HIST_EXPIRE_DUPS_FIRST
setopt HIST_REDUCE_BLANKS HIST_VERIFY AUTOCD NOBEEP NUMERIC_GLOB_SORT

ZSH_CACHE_DIR="$XDG_CACHE_HOME/zsh"
[[ -d ${HISTFILE:h} && -d $ZSH_CACHE_DIR ]] || mkdir -p "${HISTFILE:h}" "$ZSH_CACHE_DIR"

# Completion
if [[ -z $LS_COLORS ]] && (( $+commands[dircolors] )); then
  eval "$(dircolors -b)"
fi
autoload -Uz compinit
() {
  local dump="$ZSH_CACHE_DIR/zcompdump-${HOST%%.*}-$ZSH_VERSION"
  local signature="${(j.:.)fpath}" previous
  [[ -r $dump.paths ]] && previous=$(<"$dump.paths")
  if [[ $signature != "$previous" || $ZDOTDIR/.zshrc -nt $dump ]]; then
    command rm -f -- "$dump" "$dump.zwc"
  fi
  compinit -i -d "$dump" || return 1
  [[ $signature == "$previous" ]] || print -r -- "$signature" >| "$dump.paths"
}
_comp_options+=(globdots)
zstyle ':completion:*' use-cache yes
zstyle ':completion:*' cache-path "$ZSH_CACHE_DIR/completions"
setopt MENU_COMPLETE
zstyle ':completion:*' menu select
zstyle ':completion:*' group-name ''
zstyle ':completion:*:descriptions' format '%F{cyan}-- %d --%f'
zstyle ':completion:*' matcher-list 'm:{a-zA-Z}={A-Za-z}' 'r:|[._-]=* r:|=*'
zstyle ':completion:*' list-colors "${(s.:.)LS_COLORS}"

# Only ask the CLI for completions on first use when the system has none.
_myzsh_cli_completion() {
  local cli=${words[1]:t} script
  [[ $cli == (docker|kubectl) ]] || return 1
  script=$(command "$cli" completion zsh 2>/dev/null) || return 1
  eval "$script"
  (( $+functions[_$cli] )) && "_$cli" "$@"
}
for _cli in docker kubectl; do
  (( $+commands[$_cli] && ! $+_comps[$_cli] )) && compdef _myzsh_cli_completion "$_cli"
done
unset _cli

# Cache only generated code. The key also detects replacements with an old mtime.
zmodload -F zsh/stat b:zstat
_myzsh_init() {
  local exe=${commands[$1]} cache="$ZSH_CACHE_DIR/$1.zsh" key header code tmp icon
  local -A info
  [[ -x $exe ]] && zstat -H info "$exe" || return 0
  key="# ${(q)exe} $info[inode] $info[ctime] $*"
  case $1 in
    starship) key+=" ${(q)HOST} ${(q)TERM} ${+NO_COLOR}" ;;
    zoxide)   key+=" ${(q)_ZO_FZF_OPTS} ${(q)_ZO_RESOLVE_SYMLINKS} ${(q)_ZO_ECHO}" ;;
  esac
  if [[ -s $cache && $cache -nt $exe && $cache -nt $ZDOTDIR/.zshrc &&
        $cache -nt $STARSHIP_CONFIG && $cache -nt /etc/os-release ]] &&
      IFS= read -r header < "$cache" && [[ $header == "$key" ]]; then
    source "$cache"
    return
  fi

  code=$(command "$@") && [[ -n $code ]] || return 1
  if [[ $1 == starship ]]; then
    icon=$(command starship module os) || return 1
    code+=$'\n'"export MYZSH_OS=${(qq)icon}"
    # The bundled theme needs no right-hand prompt process.
    [[ $(<"$STARSHIP_CONFIG") == *right_format* ]] || code+=$'\nRPROMPT='
  fi
  if tmp=$(mktemp "$cache.XXXXXXXX" 2>/dev/null); then
    print -r -- "$key"$'\n'"$code" >| "$tmp" && command mv -f "$tmp" "$cache" || command rm -f "$tmp"
  fi
  eval "$code"
}

_myzsh_init zoxide init zsh
source "$ZDOTDIR/config/fzf.zsh"
[[ -t 0 && -o zle ]] && _myzsh_init fzf --zsh 2>/dev/null
source "$ZDOTDIR/config/aliases.zsh"
source "$ZDOTDIR/config/plugins.zsh"
source "$ZDOTDIR/config/bindings.zsh"

if (( $+commands[starship] )); then
  export VIRTUAL_ENV_DISABLE_PROMPT=1
  _myzsh_init starship init zsh
fi
unfunction _myzsh_init

[[ ! -r $ZDOTDIR/local.zsh ]] || source "$ZDOTDIR/local.zsh"
