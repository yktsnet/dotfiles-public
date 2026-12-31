#!/usr/bin/env bash
# Feed payloads to static-check.sh and check that convention violations stop with exit 2,
# and that valid files and out-of-scope paths are not falsely flagged.
#
#   bash .claude/hooks/tests/static-check.test.sh
HOOK="${1:-$(dirname "$0")/../static-check.sh}"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
fails=0

judge() { # judge <file_path>
  local p rc
  p=$(jq -n --arg f "$1" '{tool_name:"Edit",tool_input:{file_path:$f}}')
  printf '%s' "$p" | bash "$HOOK" >/dev/null 2>&1
  rc=$?
  if [ "$rc" -eq 2 ]; then echo fail; elif [ "$rc" -eq 0 ]; then echo ok; else echo "rc=$rc"; fi
}

report() { # report <expected> <result> <description>
  if [ "$2" = "$1" ]; then
    printf '  ok   %-5s %s\n' "$2" "$3"
  else
    printf '  FAIL %-5s (want %s) %s\n' "$2" "$1" "$3"; fails=$((fails + 1))
  fi
}

make_file() { # make_file <relpath> <content>
  local path="$TMP/$1"
  mkdir -p "$(dirname "$path")"
  printf '%s\n' "$2" > "$path"
  printf '%s' "$path"
}

echo "== zsh conventions: fail =="
f=$(make_file "home-manager/modules/zsh/functions/bad1.sh" 'foo() { uname -s; }')
report fail "$(judge "$f")" "uname in zsh/functions"

f=$(make_file "home-manager/modules/zsh/functions/bad2.sh" 'foo() { [[ "$OSTYPE" == darwin* ]]; }')
report fail "$(judge "$f")" "\$OSTYPE in zsh/functions"

f=$(make_file "home-manager/modules/zsh/functions/bad3.sh" 'foo() { sed -i "s/a/b/" x; }')
report fail "$(judge "$f")" "sed -i in zsh/functions"

f=$(make_file "home-manager/modules/zsh/functions/bad4.sh" 'foo() { xdg-open https://example.com; }')
report fail "$(judge "$f")" "xdg-open in zsh/functions"

echo "== zsh conventions: pass =="
f=$(make_file "home-manager/modules/zsh/functions/good.sh" 'foo() { _is_darwin && _open https://example.com; }')
report ok "$(judge "$f")" "uses the os.sh shims"

f=$(make_file "home-manager/modules/zsh/functions/os.sh" '_is_darwin() { [[ "$(uname -s)" == Darwin ]]; }')
report ok "$(judge "$f")" "os.sh itself is excluded"

f=$(make_file "home-manager/modules/zsh/functions/comment.sh" '# keep uname inside os.sh
foo() { _is_darwin; }')
report ok "$(judge "$f")" "uname in a comment line"

f=$(make_file "home-manager/modules/zsh/functions/tests/t.sh" 'uname -s')
report ok "$(judge "$f")" "tests/ is excluded"

f=$(make_file "scripts/run.sh" '#!/usr/bin/env bash
uname -s')
report ok "$(judge "$f")" "shell scripts outside zsh/functions are out of scope"

echo "== nix conventions: fail =="
f=$(make_file "dotfiles-public/bad1.nix" '{ environment.shellAliases = { ll = "ls -l"; }; }')
report fail "$(judge "$f")" "environment.shellAliases in dotfiles-public/*.nix"

f=$(make_file "dotfiles-public/bad2.nix" '{ environment.sessionVariables = { FOO = "1"; }; }')
report fail "$(judge "$f")" "environment.sessionVariables in dotfiles-public/*.nix"

echo "== nix conventions: pass =="
f=$(make_file "dotfiles-public/good.nix" '{ environment.variables = { FOO = "1"; }; }')
report ok "$(judge "$f")" "environment.variables in dotfiles-public/*.nix"

f=$(make_file "dotfiles-public/comment.nix" '{ # environment.shellAliases
  environment.variables = {}; }')
report ok "$(judge "$f")" "environment.shellAliases in a comment"

if [ "$fails" -eq 0 ]; then echo "all as expected"; else echo "FAIL: $fails"; fi
exit $((fails > 0))
