# Keep one repository per line; setup.sh reads this list directly.
zplugins=(
  zsh-users/zsh-autosuggestions
  zdharma-continuum/fast-syntax-highlighting
  zsh-users/zsh-history-substring-search
)
[[ -o interactive ]] || return 0

ZSH_AUTOSUGGEST_STRATEGY=(history completion)
ZSH_AUTOSUGGEST_MANUAL_REBIND=1
ZSH_AUTOSUGGEST_COMPLETION_IGNORE='(?|*[[:space:]])'
: ${FAST_WORK_DIR:=$XDG_CACHE_HOME/fsh}

for _plugin in ${zplugins:t}; do
  _dir="$XDG_DATA_HOME/zsh/plugins/$_plugin"
  if [[ $_plugin == fast-syntax-highlighting && -d $_dir && ! -e $FAST_WORK_DIR/secondary_theme.zsh ]]; then
    command mkdir -p "$FAST_WORK_DIR" && command cp "$_dir/share/free_theme.zsh" "$FAST_WORK_DIR/secondary_theme.zsh"
  fi
  [[ -r $_dir/$_plugin.plugin.zsh ]] && source "$_dir/$_plugin.plugin.zsh"
done
unset _plugin _dir

if (( ${+FAST_HIGHLIGHT_STYLES[path-to-dir]} )); then
  FAST_HIGHLIGHT_STYLES[path-to-dir]=${FAST_HIGHLIGHT_STYLES[path]:-fg=magenta}
fi

myzsh() {
  local setup="$ZDOTDIR/setup.sh"
  case "$*" in
    update)           sh "$setup" --update ;;
    'update tools')   sh "$setup" --update --tools ;;
    'update plugins') sh "$setup" --update --plugins ;;
    uninstall)        sh "$setup" --uninstall ;;
    reload)           exec zsh ;;
    check)
      local -a missing=()
      (( $+functions[_zsh_autosuggest_start] ))      || missing+=(zsh-autosuggestions)
      (( $+functions[_zsh_highlight] ))              || missing+=(fast-syntax-highlighting)
      (( $+widgets[history-substring-search-up] ))   || missing+=(zsh-history-substring-search)
      printf '%-10s %s (%s)\n' "zsh" "$ZSH_VERSION" "$ZDOTDIR"
      if (( $#missing )); then
        printf '%-10s missing: %s\n' "plugins" "${(j:, :)missing}" >&2
        return 1
      fi
      local -a names=(${zplugins:t})
      printf '%-10s ok (%s)\n' "plugins" "${(j:, :)names}"
      sh "$setup" --check ;;
    version)
      local rev
      rev=$(git -C "$ZDOTDIR" describe --always --dirty 2>/dev/null) || rev=local
      printf '%-10s %s\n%-10s %s\n' "my-zsh" "$rev" "zsh" "$ZSH_VERSION"
      sh "$setup" --version ;;
    *)
      print -u2 'usage: myzsh update [tools|plugins] | uninstall | check | reload | version'
      return 2 ;;
  esac
}
