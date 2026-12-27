#!/usr/bin/env bash
# PostToolUse hook (Edit|Write|NotebookEdit): right after an edit, check that file's syntax and the conventions a machine can check.
#
# Each repo's CLAUDE.md lists py_compile / nix-instantiate --parse as "means of static checking",
# but running them is left to the model's discretion, and nobody notices when it forgets. If a session
# ends holding a broken .nix, CI (nix-eval) or the user's rebuild is the next to notice.
# Move that round trip up to right after the edit, and also enforce here the CLAUDE.md rules a machine can judge without false positives.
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

check_zsh_conventions() {
  local f="$1"
  case "$f" in
    */00archive/*|*/tests/*|*/os.sh) return 0 ;;
    */home-manager/modules/zsh/functions/*.sh) ;;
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
        "Handle OS differences through the os.sh shims (_is_darwin / _sed_i / _open / _linux_only). Do not write uname / \$OSTYPE / sed -i / xdg-open directly in function bodies."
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
    command -v nix-instantiate >/dev/null 2>&1 || exit 0
    out=$(nix-instantiate --parse "$file_path" 2>&1 >/dev/null) \
      || fail "nix-instantiate --parse failed ($file_path)" "$out"
    ;;
  *.sh)
    # Valid syntax differs between zsh and bash. Without a shebang, assume zsh only under
    # home-manager/modules/zsh, and do not check what cannot be determined (a false positive would prompt a bogus fix)
    shebang=$(head -n 1 "$file_path")
    case "$shebang:$file_path" in
      *zsh*:*) shell=zsh ;;
      *bash*:*) shell=bash ;;
      *:*/home-manager/modules/zsh/*) shell=zsh ;;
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
