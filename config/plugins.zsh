zplugins=(
  zsh-users/zsh-autosuggestions
  zdharma-continuum/fast-syntax-highlighting
  zsh-users/zsh-history-substring-search
)
[[ -o interactive ]] || return 0

ZPLUGINDIR="$XDG_DATA_HOME/zsh/plugins"
ZSH_AUTOSUGGEST_STRATEGY=(history completion)
ZSH_AUTOSUGGEST_MANUAL_REBIND=1
ZSH_AUTOSUGGEST_COMPLETION_IGNORE='?'

# Use the bundled theme instead of letting the plugin download it.
: ${FAST_WORK_DIR:=$XDG_CACHE_HOME/fsh}
_myzsh_missing=()
for _repo in $zplugins; do
  _name=${_repo:t}
  _dir="$ZPLUGINDIR/$_name"
  [[ -d $_dir ]] || _dir="$ZDOTDIR/plugins/$_name"
  _entry="$_dir/$_name.plugin.zsh"
  if [[ $_name == fast-syntax-highlighting && -r $_entry && ! -e $FAST_WORK_DIR/secondary_theme.zsh ]]; then
    command mkdir -p "$FAST_WORK_DIR" &&
      command cp "$_dir/share/free_theme.zsh" "$FAST_WORK_DIR/secondary_theme.zsh" || _entry=''
  fi
  if [[ ! -r $_entry ]] || ! source "$_entry"; then
    _myzsh_missing+=("$_name")
  fi
done
unset _repo _name _dir _entry

if (( ${+FAST_HIGHLIGHT_STYLES[path-to-dir]} )); then
  FAST_HIGHLIGHT_STYLES[path-to-dir]=${FAST_HIGHLIGHT_STYLES[path]:-fg=magenta}
fi

# Probe only enabled integrations. An ordinary plugin just needs to load.
_myzsh_check() {
  local plugin
  local -a missing=($_myzsh_missing)
  for plugin in $zplugins; do
    case ${plugin:t} in
      zsh-history-substring-search) (( $+widgets[history-substring-search-up] )) ;;
      zsh-autosuggestions) (( $+functions[_zsh_autosuggest_start] )) ;;
      fast-syntax-highlighting) (( $+functions[_zsh_highlight] )) ;;
    esac || missing+=("${plugin:t}")
  done
  if (( $#missing )); then
    print -u2 -- "Plugins not loaded: ${(u)missing}"
    return 1
  fi
  if [[ ! -w ${HISTFILE:h} || ( -e $HISTFILE && ! -w $HISTFILE ) || ! -w $ZSH_CACHE_DIR ]]; then
    print -u2 'Cannot write history or completion cache'
    return 1
  fi
  if (( ! $+functions[compdef] )) || [[ ! -r $STARSHIP_CONFIG ]]; then
    print -u2 'Check completion and Starship configuration'
    return 1
  fi
}

zplugin-sync()   { sh "$ZDOTDIR/install.sh" --plugins }
zplugin-update() { myzsh update plugins }

myzsh() {
  local installer="$ZDOTDIR/install.sh"
  case "$*" in
    update) sh "$installer" --update ;;
    'update tools') sh "$installer" --update --tools ;;
    'update plugins') sh "$installer" --update --plugins ;;
    reload) exec zsh ;;
    check)
      print -r -- "Zsh $ZSH_VERSION  $ZDOTDIR"
      _myzsh_check && sh "$installer" --check && print OK ;;
    version)
      print -n 'my-zsh '
      [[ -e $ZDOTDIR/.git ]] && git -C "$ZDOTDIR" describe --always --dirty 2>/dev/null || print 'local'
      [[ ! -r $XDG_STATE_HOME/zsh/versions ]] || command cat "$XDG_STATE_HOME/zsh/versions" ;;
    *) print -u2 'usage: myzsh update [tools|plugins] | check | reload | version'
       return 2 ;;
  esac
}
