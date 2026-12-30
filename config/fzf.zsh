(( $+commands[fzf] )) || return 0

export FZF_DEFAULT_OPTS='--height=60% --layout=reverse --border=rounded'

if (( $+commands[fd] )); then
  export FZF_DEFAULT_COMMAND='fd --type f --hidden --exclude .git --strip-cwd-prefix'
  export FZF_CTRL_T_COMMAND=$FZF_DEFAULT_COMMAND
fi

if (( $+commands[bat] )); then
  export FZF_CTRL_T_OPTS="--preview 'bat --color=always --style=numbers --line-range=:500 -- {}' --preview-window=right:60%:wrap"
fi

[[ ! -t 0 || ! -o zle ]] || _myzsh_init fzf --zsh 2>/dev/null
