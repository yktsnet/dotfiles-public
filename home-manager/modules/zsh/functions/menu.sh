# Common implementation of the selection UI and y/N confirmation.
# If each function writes its own fzf call and read, the default (when only Enter is pressed) and the
# handling of Esc / Ctrl-C diverge per function, and it becomes unclear which way a destructive operation goes. So unify them.

# Usage:
#   choice=$(_pick "prompt" "key1<TAB>label1" "key2<TAB>label2") || return 1
# key and label are tab-separated. Only the chosen key goes to stdout.
_pick() {
  emulate -L zsh
  local prompt="$1"
  shift

  local sel
  sel=$(printf '%s\n' "$@" \
    | fzf --prompt="${prompt}> " \
          --delimiter=$'\t' --with-nth=2..) || return 1
  [[ -z "$sel" ]] && return 1

  printf '%s\n' "${sel%%$'\t'*}"
}

# Multi-select version of _pick. Returns the key of each row marked with Tab, one per line
_pick_multi() {
  emulate -L zsh
  local prompt="$1"
  shift

  local -a sel
  sel=("${(@f)$(printf '%s\n' "$@" \
    | fzf --multi --prompt="${prompt}> " \
          --delimiter=$'\t' --with-nth=2..)}") || return 1
  [[ -z "${sel[1]}" ]] && return 1

  printf '%s\n' "${sel[@]%%$'\t'*}"
}

# Usage:
#   _confirm "delete branch?" || return 0     # default No
#   _confirm "continue?" y || return 0        # default Yes
_confirm() {
  emulate -L zsh
  local msg="$1"
  local default="${2:-n}"

  local hint="[y/N]"
  [[ "$default" == [yY] ]] && hint="[Y/n]"

  local ans
  print -n "${msg} ${hint}: "
  # Fall back to the default when the read itself fails (Ctrl-D / non-interactive)
  read -r ans || ans=""
  [[ -z "$ans" ]] && ans="$default"

  [[ "$ans" == [yY]* ]]
}
