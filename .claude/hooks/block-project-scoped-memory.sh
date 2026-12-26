#!/usr/bin/env bash
# PreToolUse hook (Edit|Write|Bash): deny writes to project-scoped memory directories.
#
# The harness system prompt points to ~/.claude/projects/<project>/memory/ as the place
# for persistent memory, but in this environment the source of truth is ~/memory/.
# Neither knows about the other, so left alone, degraded duplicate memories pile up on the
# project side, never show up in the list, and are never found.
#
# Writes through the shell (cat > etc.) bypass Write, so Bash is covered too.
# The matching shape is kept in line with gate-memory-write.sh.
payload=$(cat)
home="${HOME}"
tool_name=$(printf '%s' "$payload" | jq -r '.tool_name // ""')

deny() {
  jq -n --arg dst "$1" '{
    hookSpecificOutput: {
      hookEventName: "PreToolUse",
      permissionDecision: "deny",
      permissionDecisionReason: ("~/.claude/projects/*/memory/ is not used in this environment. The source of truth for persistent memory is directly under ~/memory/, with no subdirectories and no index file. Before writing, read the memory-write skill, and first get approval from the user and confirm that no skill / docs is a place for it. If you write it, the destination is " + $dst + ".")
    }
  }'
  exit 0
}

if [ "$tool_name" = Bash ]; then
  cmd=$(printf '%s' "$payload" | jq -r '.tool_input.command // ""')
  # Let reads (cat / grep / ls) through and catch only the writing side
  printf '%s' "$cmd" \
    | grep -Eq '(>>?|tee|cp|mv|install|rm|sed -i|perl -pi)[^|&;]*/\.claude/projects/[^[:space:]]*/memory/' \
    || exit 0
  deny "${home}/memory/<name>.md"
fi

file_path=$(printf '%s' "$payload" | jq -r '.tool_input.file_path // ""')

case "$file_path" in
  "$home"/.claude/projects/*/memory/*)
    deny "${home}/memory/$(basename "$file_path")" ;;
esac

exit 0
