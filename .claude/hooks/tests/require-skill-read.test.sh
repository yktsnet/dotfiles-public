#!/usr/bin/env bash
# Check that require-skill-read.sh blocks edits to watched paths until the matching skill
# has been read in the transcript, and passes otherwise.
#
#   bash .claude/hooks/tests/require-skill-read.test.sh
HOOK="$(cd "$(dirname "$0")/.." && pwd)/require-skill-read.sh"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
fails=0

verdict() { # verdict <expected deny|silent> <label>, payload on stdin
  local got=silent
  bash "$HOOK" | grep -q '"permissionDecision": *"deny"' && got=deny
  [ "$got" = "$1" ] && return
  printf 'FAIL want=%s got=%s  %s\n' "$1" "$got" "$2"
  fails=$((fails + 1))
}

run_case() { # run_case <expected> <label> <file_path> [transcript_path]
  local expected="$1" label="$2" path="$3" transcript="${4:-}"
  if [ -n "$transcript" ]; then
    jq -nc --arg p "$path" --arg t "$transcript" '{tool_name:"Edit",transcript_path:$t,tool_input:{file_path:$p}}' \
      | verdict "$expected" "$label"
  else
    jq -nc --arg p "$path" '{tool_name:"Edit",tool_input:{file_path:$p}}' \
      | verdict "$expected" "$label"
  fi
}

empty_t="$work/empty.jsonl"
printf '{"message":{"role":"user","content":"hello"}}\n' >"$empty_t"

skill_sops_t="$work/skill-sops.jsonl"
printf '{"message":{"role":"assistant","content":[{"type":"tool_use","name":"Skill","input":{"skill":"sops-secrets"}}]}}\n' >"$skill_sops_t"

cmd_sops_t="$work/cmd-sops.jsonl"
printf '{"message":{"role":"user","content":[{"type":"text","text":"<command-name>/sops-secrets</command-name>"}]}}\n' >"$cmd_sops_t"

read_sops_t="$work/read-sops.jsonl"
printf '{"message":{"role":"assistant","content":[{"type":"tool_use","name":"Read","input":{"file_path":"/home/user/.claude/skills/sops-secrets/SKILL.md"}}]}}\n' >"$read_sops_t"

# Unrelated path passes even with empty transcript
run_case silent "unrelated path" "$HOME/dotfiles/README.md" "$empty_t"

# Missing or unreadable transcript passes (cross-harness compatibility)
run_case silent "no transcript_path" "$HOME/dotfiles/.sops.yaml"
run_case silent "missing transcript file" "$HOME/dotfiles/.sops.yaml" "$work/does-not-exist.jsonl"

# Watched paths without matching skill in transcript are denied
run_case deny ".sops.yaml without skill" "$HOME/dotfiles/.sops.yaml" "$empty_t"
run_case deny "devices/secrets.nix without skill" "$HOME/dotfiles/devices/secrets.nix" "$empty_t"
run_case deny "tilde path without skill" "~/dotfiles/.sops.yaml" "$empty_t"

# Matching skill via Skill tool, slash command, or direct SKILL.md Read passes
run_case silent "Skill tool for sops-secrets" "$HOME/dotfiles/.sops.yaml" "$skill_sops_t"
run_case silent "slash command for sops-secrets" "$HOME/dotfiles/.sops.yaml" "$cmd_sops_t"
run_case silent "Read of SKILL.md for sops-secrets" "$HOME/dotfiles/devices/secrets.nix" "$read_sops_t"

[ "$fails" -eq 0 ] || { echo "$fails failed"; exit 1; }
echo "all passed"
