#!/usr/bin/env bash
# Check the hook selection, aggregation, --skip and parallel start of pre-tool-dispatch.sh.
# Two kinds: with the real hooks, and with the dispatcher copied to a temp dir running dummy child hooks.
#
#   bash .claude/hooks/tests/pre-tool-dispatch.test.sh
HOOK="${1:-$(dirname "$0")/../pre-tool-dispatch.sh}"
HOOK=$(cd "$(dirname "$HOOK")" && pwd)/$(basename "$HOOK")
fails=0

report() { # report <expected> <result> <description>
  if [ "$2" = "$1" ]; then
    printf 'ok   %-8s %s\n' "$2" "$3"
  else
    printf 'FAIL %-8s (want %s) %s\n' "$2" "$1" "$3"
    fails=$((fails + 1))
  fi
}

# Classify output and exit code as deny / ask / advise / silent / exit2
classify() { # classify <dispatcher> <payload> [args...]
  local hook="$1" payload="$2" out rc
  shift 2
  out=$(printf '%s' "$payload" | bash "$hook" "$@" 2>/dev/null)
  rc=$?
  if [ "$rc" -eq 2 ]; then echo exit2
  elif [ "$rc" -ne 0 ]; then echo "rc=$rc"
  elif printf '%s' "$out" | grep -q '"permissionDecision": *"deny"'; then echo deny
  elif printf '%s' "$out" | grep -q '"permissionDecision": *"ask"'; then echo ask
  elif printf '%s' "$out" | grep -q additionalContext; then echo advise
  elif [ -z "$out" ]; then echo silent
  else echo other
  fi
}

bash_payload() { jq -nc --arg c "$1" --arg d "$PWD" '{tool_name:"Bash",cwd:$d,tool_input:{command:$c}}'; }

echo '# real hooks'
report deny "$(classify "$HOOK" "$(bash_payload 'pip install requests')")" 'Bash: pip install is denied'
report advise "$(classify "$HOOK" "$(bash_payload 'npm run dev')")" 'Bash: dev server gets route-browser-to-crit advice'
report silent "$(classify "$HOOK" "$(bash_payload 'npm run dev')" --skip=route-browser-to-crit)" 'Bash: no advice with --skip=route-browser-to-crit'
report silent "$(classify "$HOOK" "$(bash_payload 'git status')")" 'Bash: unrelated command has no output'
report silent "$(classify "$HOOK" '{"tool_name":"Read","tool_input":{"file_path":"/tmp/x"}}')" 'Read: out-of-scope tool has no output'

echo '# dummy child hooks'
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
all="block-non-nix-install relay-target-repo-hooks no-branch-in-checkout route-browser-to-crit block-live-claude-config-edit block-new-skill-md"

# setup <name=behavior>...  behavior: deny / ask / ctx / exit2 / fail / sleep. Unlisted children only record the call and pass
setup() {
  rm -rf "$work/d" && mkdir -p "$work/d"
  cp "$HOOK" "$work/d/pre-tool-dispatch.sh"
  local h body spec
  for h in $all require-skill-read; do
    body=""
    for spec in "$@"; do
      [ "${spec%%=*}" = "$h" ] && body="${spec#*=}"
    done
    case "$body" in
      deny) body="echo '{\"hookSpecificOutput\":{\"permissionDecision\":\"deny\",\"permissionDecisionReason\":\"$h\"}}'" ;;
      ask) body="echo '{\"hookSpecificOutput\":{\"permissionDecision\":\"ask\",\"permissionDecisionReason\":\"$h\"}}'" ;;
      ctx) body="echo '{\"hookSpecificOutput\":{\"additionalContext\":\"$h\"}}'" ;;
      exit2) body="echo 'blocked by $h' >&2; exit 2" ;;
      fail) body="exit 1" ;;
      badjson) body="echo '{not valid json'" ;;
      sleep) body="sleep 1" ;;
    esac
    printf '#!/usr/bin/env bash\ncat >/dev/null\necho %s >>"%s/called"\n%s\nexit 0\n' "$h" "$work/d" "$body" >"$work/d/$h.sh"
    chmod +x "$work/d/$h.sh"
  done
}
D="$work/d/pre-tool-dispatch.sh"
called() { sort "$work/d/called" 2>/dev/null | tr '\n' ' '; }
expect_called() { printf '%s\n' "$@" | sort | tr '\n' ' '; }
edit_hooks="block-live-claude-config-edit require-skill-read"

setup
classify "$D" '{"tool_name":"Edit","tool_input":{}}' >/dev/null
report match "$([ "$(called)" = "$(expect_called $edit_hooks)" ] && echo match || echo "$(called)")" 'Edit: starts only the file hooks'

setup
classify "$D" '{"tool_name":"Write","tool_input":{}}' >/dev/null
report match "$([ "$(called)" = "$(expect_called $edit_hooks block-new-skill-md)" ] && echo match || echo "$(called)")" 'Write: starts file hooks + block-new-skill-md'

setup
classify "$D" '{"tool_name":"Bash","tool_input":{}}' >/dev/null
report match "$([ "$(called)" = "$(expect_called $all)" ] && echo match || echo "$(called)")" 'Bash: starts all Bash hooks'

setup block-non-nix-install=ask route-browser-to-crit=deny
report deny "$(classify "$D" '{"tool_name":"Bash","tool_input":{}}')" 'deny wins when both ask and deny match'

setup block-live-claude-config-edit=ask route-browser-to-crit=ctx
report ask "$(classify "$D" '{"tool_name":"Bash","tool_input":{}}')" 'ask alone (+ advice) is ask'

setup block-live-claude-config-edit=exit2 require-skill-read=ask
report exit2 "$(classify "$D" '{"tool_name":"Edit","tool_input":{}}')" 'exit 2 if any child exits 2'
err=$(printf '%s' '{"tool_name":"Edit","tool_input":{}}' | bash "$D" 2>&1 >/dev/null)
report same "$([ "$err" = 'blocked by block-live-claude-config-edit' ] && echo same || echo "$err")" 'returns the stderr of exit 2 as is'

setup route-browser-to-crit=ctx block-non-nix-install=ctx
out=$(printf '%s' '{"tool_name":"Bash","tool_input":{}}' | bash "$D" | jq -r '.hookSpecificOutput.additionalContext')
report joined "$([ "$out" = "block-non-nix-install
route-browser-to-crit" ] && echo joined || echo "$out")" 'joins additionalContext with newlines'

setup
report silent "$(classify "$D" '{"tool_name":"Bash","tool_input":{}}')" 'all passing means no output, exit 0'

setup route-browser-to-crit=deny
report silent "$(classify "$D" '{"tool_name":"Bash","tool_input":{}}' --skip=route-browser-to-crit)" 'a child named by --skip is not called'

echo '# failing child hooks'
names() { # names <hook> <description>: the last payload is refused with a message that names the hook
  err=$(printf '%s' '{"tool_name":"Edit","tool_input":{}}' | bash "$D" 2>&1 >/dev/null)
  report named "$(case "$err" in *"$1"*) echo named ;; *) echo "$err" ;; esac)" "$2"
}
setup require-skill-read=fail block-live-claude-config-edit=ask
report exit2 "$(classify "$D" '{"tool_name":"Edit","tool_input":{}}')" 'a child that exits 1 blocks, even next to an ask'
names require-skill-read 'the message names the failed hook'

setup require-skill-read=deny block-live-claude-config-edit=fail
report deny "$(classify "$D" '{"tool_name":"Edit","tool_input":{}}')" 'a real deny keeps its own reason'

setup
rm "$work/d/require-skill-read.sh"
report exit2 "$(classify "$D" '{"tool_name":"Edit","tool_input":{}}')" 'a missing child blocks'
names require-skill-read 'the message names the missing hook'
report silent "$(classify "$D" '{"tool_name":"Edit","tool_input":{}}' --skip=require-skill-read)" 'a missing child named by --skip passes'

setup
report exit2 "$(classify "$D" '{"tool_name":')" 'input that is not JSON blocks'

setup require-skill-read=badjson
report exit2 "$(classify "$D" '{"tool_name":"Edit","tool_input":{}}')" 'a child that prints invalid JSON blocks'
names require-skill-read 'the message names the hook that printed invalid JSON'

echo '# real hooks with a broken parser'
rm -rf "$work/d" && mkdir "$work/d"
cp -R "$(dirname "$HOOK")"/*.sh "$(dirname "$HOOK")/lib" "$work/d"
echo 'def broken(' >"$work/d/lib/shell_segments.py"
for c in 'pip install x' 'git switch x' 'npm run dev' 'echo x > ~/.claude/settings.json' 'cd /tmp && ls'; do
  got=$(classify "$D" "$(bash_payload "$c")")
  [ "$got" = deny ] && got=exit2
  report exit2 "$got" "$c"
done
for spec in 'block-non-nix-install|pip install x' 'route-browser-to-crit|npm run dev' 'block-live-claude-config-edit|echo x > ~/.claude/settings.json' 'relay-target-repo-hooks|cd /tmp && ls'; do
  bash_payload "${spec#*|}" | "$work/d/${spec%%|*}.sh" >/dev/null 2>&1
  report rc=1 "rc=$?" "${spec%%|*} reports the failure itself"
done
report silent "$(classify "$D" "$(bash_payload 'ls')")" 'a command that needs no parser still runs'

setup block-live-claude-config-edit=sleep require-skill-read=sleep
start=$(date +%s)
classify "$D" '{"tool_name":"Edit","tool_input":{}}' >/dev/null
elapsed=$(($(date +%s) - start))
report parallel "$([ "$elapsed" -le 2 ] && echo parallel || echo "${elapsed}s")" 'two 1-second children run in parallel (within 2s)'

if [ "$fails" -eq 0 ]; then
  echo "all passed"
else
  echo "$fails failed"
  exit 1
fi
