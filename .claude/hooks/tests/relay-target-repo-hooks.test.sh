#!/usr/bin/env bash
# Check the verdicts of relay-target-repo-hooks.sh. Create temporary target and launch repos, put deny rules and
# hooks in the target, and feed commands. Commands are not executed; only the hook's verdict is checked.
set -u
hook="$(cd "$(dirname "$0")/.." && pwd)/relay-target-repo-hooks.sh"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

mk() { git init -q -b main "$1" && git -C "$1" commit -q --allow-empty -m init; }
here="$tmp/here"; there="$tmp/there"
mk "$here"; mk "$there"
mkdir -p "$there/.claude/hooks"
cat > "$there/.claude/settings.json" <<'JSON'
{"permissions":{"deny":["Bash(git push * deploy*)","Bash(gh workflow run *)"]},
 "hooks":{"PreToolUse":[{"matcher":"Bash","hooks":[{"type":"command","command":"$CLAUDE_PROJECT_DIR/.claude/hooks/no-touch.sh"}]}]}}
JSON
# Target hook: block when cwd is inside the target and touch is run (also checks that cwd and CLAUDE_PROJECT_DIR are passed)
cat > "$there/.claude/hooks/no-touch.sh" <<'SH'
#!/usr/bin/env bash
in=$(cat)
case "$in" in *touch*) ;; *) exit 0 ;; esac
[ -f "$CLAUDE_PROJECT_DIR/.claude/settings.json" ] || exit 0
printf 'no touch\nin this repo\n' >&2; exit 2
SH
chmod +x "$there/.claude/hooks/no-touch.sh"
git -C "$there" add .claude && git -C "$there" commit -q -m hooks
git -C "$there" worktree add -q -b work/x "$tmp/there-wt"

fail=0
check() { # want project_dir cwd command
  input=$(python3 -c 'import json, sys; print(json.dumps({"tool_name": "Bash", "cwd": sys.argv[1], "tool_input": {"command": sys.argv[2]}}))' "$3" "$4")
  out=$(printf '%s' "$input" | CLAUDE_PROJECT_DIR="$2" "$hook" 2>/dev/null)
  case "$out" in *'"permissionDecision": "deny"'*) got=deny ;; *) got=allow ;; esac
  if [ "$got" != "$1" ]; then
    echo "FAIL want $1, got $got: [$3] $4"
    fail=1
  fi
}

# Target deny
check deny  "$here" "$here" "cd $there && git push origin deploy"
check deny  "$here" "$here" "git -C $there status; cd $there && gh workflow run ci.yml"
# Target hook (a multi-line reason is also returned joined into one line)
check deny  "$here" "$here" "cd $there && touch a"
check deny  "$here" "$here" "cd $tmp/there-wt && touch a"
# Read-only, inside the launched repo, and a worktree of the same repo as the target
check allow "$here" "$here" "git -C $there log --oneline -3"
check allow "$here" "$here" "touch a"
check allow "$there" "$there" "touch a"
check allow "$there" "$tmp/there-wt" "cd $tmp/there-wt && touch a"
# Heredoc bodies and quoted text are not treated as targets
check allow "$here" "$here" "cat <<EOF
cd $there && gh workflow run ci.yml
EOF"
check allow "$here" "$here" "echo 'cd $there && touch a'"
# Target has no settings.json
check allow "$there" "$there" "cd $here && touch a"

# Two repos that both relay: a command naming both must not make the hooks call each other endlessly.
# The relay counts its calls and stops at 5, so a regression fails here instead of filling the process table.
for r in a b; do
  mk "$tmp/$r"
  mkdir -p "$tmp/$r/.claude"
  cat > "$tmp/$r/.claude/relay.sh" <<SH
#!/usr/bin/env bash
echo x >> "$tmp/calls"
[ "\$(wc -l < "$tmp/calls")" -ge 5 ] && exit 0
exec "$hook"
SH
  chmod +x "$tmp/$r/.claude/relay.sh"
  echo '{"hooks":{"PreToolUse":[{"matcher":"Bash","hooks":[{"type":"command","command":"$CLAUDE_PROJECT_DIR/.claude/relay.sh"}]}]}}' \
    > "$tmp/$r/.claude/settings.json"
done
check allow "$tmp/a" "$tmp/a" "cd $tmp/a; ls; cd $tmp/b; ls"
calls=$(wc -l < "$tmp/calls" | tr -d ' ')
[ "$calls" = 1 ] || { echo "FAIL want 1 relayed call, got $calls"; fail=1; }

[ $fail -eq 0 ] && echo "ok"
exit $fail
