#!/usr/bin/env bash
# PreToolUse hook (Edit|Write|Bash): start the child hooks for the tool_name from the same directory and
# return one combined verdict.
# Children run in parallel. Claude Code already runs matching hooks in parallel; calling them in turn adds waiting.
# Precedence: deny (including exit 2) > ask > additionalContext only > pass. Among equals, the child earlier
# in the lists below wins.
# A child that is missing or exits with anything but 0 or 2 gave no verdict, so the call is blocked (exit 2).
# Usage: pre-tool-dispatch.sh [--skip=<hook name (without extension)>]...
set -u

dir=$(cd "$(dirname "$0")" && pwd)
skips=" "
for arg in "$@"; do
  case "$arg" in
    --skip=*) skips="$skips${arg#--skip=} " ;;
  esac
done

fail() {
  printf '%s\n' "The guard $1, so this call was not checked and is blocked. Do not work around it. Tell the user, who has to fix .claude/hooks/." >&2
  exit 2
}

tmp=$(mktemp -d) || fail "pre-tool-dispatch could not create a temporary directory"
trap 'rm -rf "$tmp"' EXIT
cat >"$tmp/in"

files="block-live-claude-config-edit require-skill-read"
tool=$(jq -r '.tool_name // empty' "$tmp/in" 2>/dev/null) || fail "pre-tool-dispatch could not read its input"
case "$tool" in
  Bash) hooks="block-non-nix-install relay-target-repo-hooks no-branch-in-checkout route-browser-to-crit block-live-claude-config-edit block-new-skill-md" ;;
  Write) hooks="$files block-new-skill-md" ;;
  Edit) hooks="$files" ;;
  *) exit 0 ;;
esac

run=""
for h in $hooks; do
  case "$skips" in *" $h "*) continue ;; esac
  run="$run $h"
  ("$dir/$h.sh" <"$tmp/in" >"$tmp/$h.out" 2>"$tmp/$h.err"; echo $? >"$tmp/$h.rc") &
done
wait

failed=""
ask=""
ctx=""
for h in $run; do
  rc=""
  [ -f "$tmp/$h.rc" ] && read -r rc <"$tmp/$h.rc"
  case "$rc" in
    0) ;;
    2)
      cat "$tmp/$h.err" >&2
      exit 2
      ;;
    *)
      failed="${failed:+$failed, }$h"
      continue
      ;;
  esac
  # A passing child has no output, so skip jq (one jq call per child makes aggregating slower than running them)
  [ -s "$tmp/$h.out" ] || continue
  if ! decision=$(jq -r '.hookSpecificOutput.permissionDecision // empty' "$tmp/$h.out" 2>/dev/null); then
    failed="${failed:+$failed, }$h"
    continue
  fi
  case "$decision" in
    deny)
      cat "$tmp/$h.out"
      exit 0
      ;;
    ask)
      [ -n "$ask" ] || ask=$h
      ;;
  esac
  c=$(jq -r '.hookSpecificOutput.additionalContext // empty' "$tmp/$h.out" 2>/dev/null)
  if [ -n "$c" ]; then
    ctx="${ctx:+$ctx
}$c"
  fi
done

[ -z "$failed" ] || fail "$failed failed"
if [ -n "$ask" ]; then
  cat "$tmp/$ask.out"
  exit 0
fi
if [ -n "$ctx" ]; then
  jq -nc --arg c "$ctx" '{hookSpecificOutput: {hookEventName: "PreToolUse", additionalContext: $c}}'
fi
exit 0
