: ${XDG_CONFIG_HOME:=$HOME/.config}
: ${XDG_CACHE_HOME:=$HOME/.cache}
: ${XDG_DATA_HOME:=$HOME/.local/share}
: ${XDG_STATE_HOME:=$HOME/.local/state}
export XDG_CONFIG_HOME XDG_CACHE_HOME XDG_DATA_HOME XDG_STATE_HOME

typeset -U path
path=("$HOME/.local/bin" "${path[@]}")

if [[ -z $LANG || $LANG == (C|POSIX) ]]; then
  export LANG=C.UTF-8
fi
# Let .zshrc run compinit once with the XDG cache directory.
skip_global_compinit=1
export STARSHIP_CONFIG="$ZDOTDIR/themes/starship.toml"

if (( $+commands[nvim] )); then
  export EDITOR=nvim
elif (( $+commands[vim] )); then
  export EDITOR=vim
else
  export EDITOR=vi
fi
export VISUAL=$EDITOR

if (( $+commands[bat] && $+commands[col] )); then
  export MANPAGER="sh -c 'col -bx | bat -l man -p'"
  export MANROFFOPT=-c
fi
