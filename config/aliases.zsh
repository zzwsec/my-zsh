if (( $+commands[eza] )); then
  alias ls='eza --icons=auto'
  alias l='eza -a --icons=auto'
  alias ll='eza -lah --icons=auto --git --time-style="+%Y-%m-%d %H:%M:%S"'
  alias tree='eza --tree --icons=auto'
  compdef eza=ls
else
  alias ls='ls --color=auto'
  alias l='ls -A --color=auto'
  if [[ ${commands[ls]:A:t} == busybox ]]; then
    alias ll='ls -lAh --color=auto'
  else
    alias ll='ls -lAh --color=auto --time-style="+%Y-%m-%d %H:%M:%S"'
  fi
fi

(( $+commands[bat] )) && alias cat='bat --paging=never'
(( $+commands[nvim] )) && alias vim='nvim'

alias grep='grep --color=auto'
if [[ ${commands[diff]:A:t} != busybox ]]; then
  alias diff='diff --color=auto'
fi

alias df='df -h'
alias yy='sed -E "/^[[:space:]]*#/d; /^[[:space:]]*$/d; s/[[:space:]]*#.*//"'
alias pp='sed -E "/^[[:space:]]*;/d; /^[[:space:]]*$/d; s/[[:space:]]*;.*//"'
alias glog='PAGER="less -F -X" git log'
alias gadog='PAGER="less -F -X" git log --all --decorate --oneline --graph'
