#!/usr/bin/env bash
# PreToolUse hook (Edit|Write|Bash): require user approval for writes to ~/memory/.
#
# An agent tends to grow persistent memory on its own in the flow of a conversation, and what
# is written that way has passed neither the criteria nor the format. This returns ask, not
# deny, because writing is a legitimate operation and the only thing needed is whether the
# user said OK. The approval prompt itself serves as the place for that approval.
#
# The source of truth is ~/memory/, but the real directory is ~/dotfiles/memory/ (where
# memory.nix links ~/memory to), so both spellings are checked.
# Writes through the shell (cat > etc.) bypass Write, so Bash is covered too.
payload=$(cat)
tool_name=$(printf '%s' "$payload" | jq -r '.tool_name // ""')
home="${HOME:-/Users/$(whoami)}"

ask() {
  jq -n --arg reason "$1" '{
    hookSpecificOutput: {
      hookEventName: "PreToolUse",
      permissionDecision: "ask",
      permissionDecisionReason: $reason
    }
  }'
  exit 0
}

reason="Writing to ~/memory/ requires the user's approval. Persistent memory is the last resort;
if a skill (including reference/) or the repo's context/ has a place for it, that is the source of truth.
Read the memory-write skill, check the criteria for whether it is needed (is it nowhere else, does
it change behavior) and the format, then propose it to the user and get approval."

if [ "$tool_name" = "Bash" ]; then
  cmd=$(printf '%s' "$payload" | jq -r '.tool_input.command // ""')
  # Let reads (cat / grep / ls) through and catch only the writing side.
  # The end of the word is checked too, so a destination that is the directory itself (cp a.md $HOME/memory) does not slip through just for lacking a trailing /
  printf '%s' "$cmd" | grep -Eq '(>>?|tee|cp|mv|install|rm|sed -i|perl -pi)[^|&;]*(/memory(/|[[:space:]"'"'"']|$)|~/memory)' || exit 0
  ask "$reason"
fi

file_path=$(printf '%s' "$payload" | jq -r '.tool_input.file_path // ""')

case "$file_path" in
  "$home"/memory/*|"$home"/dotfiles/memory/*) ask "$reason" ;;
esac

exit 0
