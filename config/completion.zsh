[[ -n $LS_COLORS ]] || (( ! $+commands[dircolors] )) || eval "$(dircolors -b)"

autoload -Uz compinit
() {
  local dump="$ZSH_CACHE_DIR/zcompdump-${HOST%%.*}-$ZSH_VERSION"
  if [[ -s $dump && ! $ZDOTDIR/config/completion.zsh -nt $dump ]]; then
    compinit -C -d "$dump"
  else
    compinit -i -d "$dump"
  fi
}

_comp_options+=(globdots)
unsetopt LIST_AMBIGUOUS

zstyle ':completion:*'              use-cache    yes
zstyle ':completion:*'              cache-path   "$ZSH_CACHE_DIR/completions"
zstyle ':completion:*'              menu         select
zstyle ':completion:*'              group-name   ''
zstyle ':completion:*'              list-colors  "${(s.:.)LS_COLORS}"
zstyle ':completion:*'              matcher-list 'm:{a-zA-Z}={A-Za-z}' 'r:|[._-]=* r:|=*'
zstyle ':completion:*:descriptions' format       '%F{cyan}-- %d --%f'

# Switch to Emacs mode before fzf binds Tab, and ignore Tab on blank lines.
bindkey -e
_myzsh_complete() { [[ $LBUFFER == *[^[:space:]]* ]] && zle expand-or-complete }
zle -N _myzsh_complete
bindkey '^I' _myzsh_complete
