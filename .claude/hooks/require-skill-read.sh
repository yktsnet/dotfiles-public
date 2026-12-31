#!/usr/bin/env bash
# PreToolUse hook (Edit|Write): require reading the corresponding skill before editing
# high-risk targets (sops secret configs).
# Checks the Claude Code session transcript for a Skill invocation, slash command, or direct
# Read of the skill's SKILL.md. Passes silently when transcript_path is absent or unreadable
# (for example, when called from another agent harness).
set -u

input=$(cat)

# Fast path: skip jq and Python unless the payload mentions one of the watched paths
case "$input" in
  *.sops.yaml*|*devices/secrets.nix*|*/secrets/*) ;;
  *) exit 0 ;;
esac

file_path=$(printf '%s' "$input" | jq -r '.tool_input.file_path // empty' 2>/dev/null) || exit 1
[ -n "$file_path" ] || exit 0

# Normalize a leading ~/ to $HOME
case "$file_path" in
  "~/"*) file_path="$HOME/${file_path#\~/}" ;;
esac

skill=""
case "$file_path" in
  */.sops.yaml|*/devices/secrets.nix|*/dotfiles/secrets/*|*/dotfiles-public/secrets/*)
    skill="sops-secrets"
    ;;
  *)
    exit 0
    ;;
esac

transcript=$(printf '%s' "$input" | jq -r '.transcript_path // empty' 2>/dev/null) || exit 1
[ -n "$transcript" ] && [ -r "$transcript" ] || exit 0

python3 - "$transcript" "$skill" <<'PY'
import json
import sys

transcript_path, required = sys.argv[1], sys.argv[2]
suffix = f"/{required}/SKILL.md"
command_tag = f"<command-name>/{required}</command-name>"


def skill_matches(name: object) -> bool:
    return isinstance(name, str) and (name == required or name.endswith(f":{required}"))


with open(transcript_path, encoding="utf-8", errors="replace") as f:
    for line in f:
        if required not in line:
            continue
        try:
            entry = json.loads(line)
        except ValueError:
            continue
        message = entry.get("message") or {}
        content = message.get("content")
        if isinstance(content, str):
            content = [{"type": "text", "text": content}]
        if not isinstance(content, list):
            continue
        for block in content:
            if not isinstance(block, dict):
                continue
            btype = block.get("type")
            if btype == "tool_use":
                name = block.get("name")
                inp = block.get("input") or {}
                if name == "Skill" and skill_matches(inp.get("skill")):
                    sys.exit(0)
                if name == "Read":
                    fp = inp.get("file_path")
                    if isinstance(fp, str) and fp.endswith(suffix):
                        sys.exit(0)
            elif btype == "text" and message.get("role") == "user":
                if command_tag in (block.get("text") or ""):
                    sys.exit(0)

sys.exit(3)
PY
rc=$?
case "$rc" in
  0) exit 0 ;;
  3) ;;
  *) exit 1 ;;
esac

jq -nc --arg skill "$skill" --arg path "$file_path" '{
  hookSpecificOutput: {
    hookEventName: "PreToolUse",
    permissionDecision: "deny",
    permissionDecisionReason: (
      "Read the " + $skill + " skill before editing " + $path + ". "
      + "Call the Skill tool for " + $skill + " now, follow its procedure, and then retry this edit."
    )
  }
}'
exit 0
