zmodload zsh/terminfo 2>/dev/null
bindkey -e
KEYTIMEOUT=3

# Keep Escape local to the completion menu so Alt shortcuts still work.
if zmodload zsh/complist 2>/dev/null; then
  bindkey -M menuselect '^[' send-break
  bindkey -M menuselect '^G' send-break
  bindkey -M menuselect '^[[Z' reverse-menu-complete
fi

_bind() {
  local widget=$1 seq
  shift
  for seq in "$@"; do
    [[ -n $seq ]] && bindkey -- "$seq" "$widget"
  done
}

_bind beginning-of-line '^[[H' '^[OH' '^[[1~' "${terminfo[khome]-}"
_bind end-of-line       '^[[F' '^[OF' '^[[4~' "${terminfo[kend]-}"
_bind delete-char       '^[[3~' "${terminfo[kdch1]-}"
_bind forward-word      '^[[1;5C' '^[Oc'
_bind backward-word     '^[[1;5D' '^[Od'

() {
  local up=up-line-or-history down=down-line-or-history
  if (( $+widgets[history-substring-search-up] && $+widgets[history-substring-search-down] )); then
    up=history-substring-search-up
    down=history-substring-search-down
  fi
  _bind "$up"   '^[[A' '^[OA' "${terminfo[kcuu1]-}"
  _bind "$down" '^[[B' '^[OB' "${terminfo[kcud1]-}"
}

unfunction _bind
