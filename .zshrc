HISTFILE="$XDG_STATE_HOME/zsh/history"
HISTSIZE=50000
SAVEHIST=50000
setopt SHARE_HISTORY EXTENDED_HISTORY HIST_IGNORE_ALL_DUPS \
       HIST_SAVE_NO_DUPS HIST_IGNORE_SPACE HIST_REDUCE_BLANKS \
       HIST_VERIFY AUTOCD NOBEEP NUMERIC_GLOB_SORT

ZSH_CACHE_DIR="$XDG_CACHE_HOME/zsh"
[[ -d ${HISTFILE:h} && -d $ZSH_CACHE_DIR ]] || mkdir -p "${HISTFILE:h}" "$ZSH_CACHE_DIR"

# Cache generated tool init scripts and rebuild when binaries or configs change.
_myzsh_init() {
  local exe=${commands[$1]} cache="$ZSH_CACHE_DIR/$1.zsh" icon
  [[ -x $exe ]] || return 0
  if [[ ! -s $cache || $exe -nt $cache || $ZDOTDIR/.zshrc -nt $cache ||
        ( $1 == starship && ( $STARSHIP_CONFIG -nt $cache || ( -e /etc/os-release && /etc/os-release -nt $cache ) ) ) ]]; then
    command "$@" >| "$cache" || { command rm -f "$cache"; return 1; }
    if [[ $1 == starship ]]; then
      icon=$(STARSHIP_SHELL= command starship module os) || { command rm -f "$cache"; return 1; }
      print -rl -- "export MYZSH_OS=${(qqqq)icon}" "RPROMPT=" >> "$cache"
    fi
  fi
  source "$cache"
}

source "$ZDOTDIR/config/completion.zsh"
_myzsh_init zoxide init zsh
source "$ZDOTDIR/config/fzf.zsh"
source "$ZDOTDIR/config/aliases.zsh"
source "$ZDOTDIR/config/plugins.zsh"
source "$ZDOTDIR/config/bindings.zsh"
_myzsh_init starship init zsh
unfunction _myzsh_init

[[ ! -r $ZDOTDIR/local.zsh ]] || source "$ZDOTDIR/local.zsh"
