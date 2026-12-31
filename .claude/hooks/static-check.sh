#!/usr/bin/env bash
# PostToolUse hook (Edit|Write|NotebookEdit): right after an edit, check that file's syntax and the conventions a machine can check.
#
# Each repo's CLAUDE.md lists py_compile / nix-instantiate --parse for static checking, but leaves running
# them to the model, and nobody notices when it forgets. If a session ends with a broken .nix, nobody finds
# out until CI or the user rebuilds.
# This hook catches that right after the edit, and also enforces the CLAUDE.md rules a machine can check without false positives.
#
# exit 2 only when a check fails (stderr goes back to the model). Silent on success.
input=$(cat)
file_path=$(printf '%s' "$input" | jq -r '.tool_input.file_path // ""')

[ -n "$file_path" ] || exit 0
[ -f "$file_path" ] || exit 0

fail() {
  printf 'static-check: %s\n%s\n' "$1" "$2" >&2
  exit 2
}

check_nix_conventions() {
  local f="$1"
  case "$f" in
    */00archive/*) return 0 ;;
    */dotfiles/*.nix|*/dotfiles-public/*.nix) ;;
    *) return 0 ;;
  esac

  local n=0 line="" code=""
  while IFS= read -r line || [ -n "$line" ]; do
    n=$((n + 1))
    code="${line%%#*}"
    if [[ "$code" == *'environment.shellAliases'* ]]; then
      fail "Nix convention violated ($f:$n)" \
        "Do not use environment.shellAliases: on nix-darwin it has no effect in non-login shells. Put aliases in zsh functions."
    fi
    if [[ "$code" == *'environment.sessionVariables'* ]]; then
      fail "Nix convention violated ($f:$n)" \
        "Do not use environment.sessionVariables: it is NixOS-only. Use environment.variables, which works on both systems."
    fi
  done < "$f"
}

check_zsh_conventions() {
  local f="$1"
  case "$f" in
    */00archive/*|*/tests/*|*/os.sh) return 0 ;;
    */zsh/functions/*.sh) ;;
    *) return 0 ;;
  esac

  local n=0 line=""
  while IFS= read -r line || [ -n "$line" ]; do
    n=$((n + 1))
    [[ "$line" =~ ^[[:space:]]*# ]] && continue
    if [[ "$line" =~ (^|[^[:alnum:]_])(uname|xdg-open)($|[^[:alnum:]_]) ]] \
      || [[ "$line" =~ (^|[^[:alnum:]_])sed[[:space:]]+-i ]] \
      || [[ "$line" == *'$OSTYPE'* ]]; then
      fail "zsh convention violated ($f:$n)" \
        "Handle OS differences through the shims in os.sh (_is_darwin / _sed_i / _open / _linux_only). Do not write uname / \$OSTYPE / sed -i / xdg-open in functions."
    fi
  done < "$f"
}

case "$file_path" in
  *.py)
    command -v python3 >/dev/null 2>&1 || exit 0
    # Keep __pycache__ out of the repo
    out=$(PYTHONPYCACHEPREFIX="${TMPDIR:-/tmp}/claude-pycache" python3 -m py_compile "$file_path" 2>&1) \
      || fail "python3 -m py_compile failed ($file_path)" "$out"
    ;;
  *.nix)
    if command -v nix-instantiate >/dev/null 2>&1; then
      out=$(nix-instantiate --parse "$file_path" 2>&1 >/dev/null) \
        || fail "nix-instantiate --parse failed ($file_path)" "$out"
    fi
    check_nix_conventions "$file_path"
    ;;
  *.sh)
    # zsh and bash accept different syntax. Without a shebang, assume zsh only under dotfiles/zsh,
    # and skip files whose shell cannot be determined (a false positive would prompt a bogus fix)
    shebang=$(head -n 1 "$file_path")
    case "$shebang:$file_path" in
      *zsh*:*) shell=zsh ;;
      *bash*:*) shell=bash ;;
      *:*/dotfiles/zsh/*|*:*/dotfiles/*/zsh/*|*:*/dotfiles-public/*/zsh/*) shell=zsh ;;
      *) shell="" ;;
    esac
    if [ -n "$shell" ] && command -v "$shell" >/dev/null 2>&1; then
      out=$("$shell" -n "$file_path" 2>&1) \
        || fail "$shell -n failed ($file_path)" "$out"
    fi
    check_zsh_conventions "$file_path"
    ;;
esac

exit 0
