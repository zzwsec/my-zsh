export XDG_CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
export XDG_CACHE_HOME="${XDG_CACHE_HOME:-$HOME/.cache}"
export XDG_DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
export XDG_STATE_HOME="${XDG_STATE_HOME:-$HOME/.local/state}"

typeset -U path
path=("$HOME/.local/bin" "${path[@]}")

# Fallback when SSH forwards a locale missing on the server.
() {
  local ch=$'\xe2\x9d\xaf'
  (( $#ch == 1 )) && return
  unset LC_ALL LC_CTYPE
  export LANG=C.UTF-8
  (( $#ch == 1 )) || export LANG=en_US.UTF-8
}

skip_global_compinit=1
export STARSHIP_CONFIG="$ZDOTDIR/themes/starship.toml"
export EDITOR=${commands[nvim]:-${commands[vim]:-vi}}
export VISUAL=$EDITOR

if (( $+commands[bat] && $+commands[col] )); then
  export MANPAGER="sh -c 'col -bx | bat -l man -p'"
  export MANROFFOPT=-c
fi
