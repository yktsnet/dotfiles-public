#!/usr/bin/env bash
# Adapter that calls Claude Code hook scripts from Antigravity CLI (agy) hooks.
# Usage: agy-hook-adapter.sh <agy event name> <Claude hook script> [args passed to the script...]
#
# agy blocks the tool call when a hook crashes, exits non-zero or returns broken JSON (the opposite of Claude Code).
# Every path exits 0 and returns one JSON object, so an adapter bug cannot block every operation.
# If a PreToolUse hook is missing or fails, or its input cannot be converted, return "ask": the call was not
# checked (Claude Code blocks it, through onFailure in .claude/settings.json). Other events pass.
set -u

event=${1:-}
script=${2:-}
[ "$#" -ge 2 ] && shift 2

# agy passes hooks a reduced environment, so assume there is no PATH
export PATH="@path@:${PATH:-}"
: "${HOME:=$(getent passwd "$(id -un)" | cut -d: -f6)}"
export HOME

state="$HOME/.local/state/agy-hooks"
input=$(cat)

# For use until the argument names are confirmed on a real machine: create ~/.local/state/agy-hooks/debug to keep the received JSON
if [ -e "$state/debug" ]; then
  printf '%s\t%s\t%s\n' "$(date -Is)" "$(basename "$script")" "$input" >>"$state/payload.log"
fi

# PreToolUse requires a decision. Empty JSON ({}) fails closed and blocks the tool call.
# A clean pass-through returns {"decision":"allow"} for PreToolUse only and {} for other events.
neutral() {
  if [ "$event" = PreToolUse ]; then
    printf '%s\n' '{"decision":"allow"}'
  else
    printf '%s\n' '{}'
  fi
  exit 0
}

# No jq here: it may be what is missing
unchecked() {
  [ "$event" = PreToolUse ] || neutral
  printf '{"decision":"ask","reason":"The guard %s %s, so this call was not checked."}\n' "$(basename "$script" | tr -cd 'A-Za-z0-9._-')" "$1"
  exit 0
}

conv_id=$(printf '%s' "$input" | jq -r '.conversationId // empty' 2>/dev/null | tr -cd 'A-Za-z0-9_-')
: "${conv_id:=default}"

# PostInvocation-only mode: return the feedback queued in PostToolUse to the model
if [ "$event" = PostInvocation ] && [ "$script" = __flush__ ]; then
  pending="$state/pending/${conv_id}.txt"
  if [ -s "$pending" ]; then
    msg=$(cat "$pending")
    rm -f "$pending"
    jq -nc --arg m "$msg" '{
      injectSteps: [{systemMessage: {systemMessage: $m}}],
      terminationBehavior: "force_continue"
    }'
    exit 0
  fi
  neutral
fi

[ -x "$script" ] || unchecked "is missing or not executable"

# On Stop, read the last response from the tail of transcriptPath into last_assistant_message.
# Map terminationReason ERROR to Claude's StopFailure, and pass through every script except notify-stop
last_msg=""
stop_active=false
stop_flag=""
effective_event="$event"
if [ "$event" = Stop ]; then
  term_reason=$(printf '%s' "$input" | jq -r '.terminationReason // empty' 2>/dev/null)
  if [ "$term_reason" = ERROR ]; then
    [ "$(basename "$script")" = notify-stop.sh ] || neutral
    effective_event="StopFailure"
  else
    stop_flag="$state/stop-active/${conv_id}_$(basename "$script")"
    if [ -e "$stop_flag" ]; then
      stop_active=true
      rm -f "$stop_flag"
    fi
    transcript=$(printf '%s' "$input" | jq -r '.transcriptPath // empty' 2>/dev/null)
    if [ -n "$transcript" ] && [ -r "$transcript" ]; then
      last_msg=$(python3 -c '
import json, sys
last = ""
try:
    with open(sys.argv[1], encoding="utf-8", errors="replace") as f:
        for line in f:
            if "PLANNER_RESPONSE" not in line:
                continue
            try:
                e = json.loads(line)
            except ValueError:
                continue
            if e.get("type") == "PLANNER_RESPONSE" and isinstance(e.get("content"), str) and e["content"]:
                last = e["content"]
except OSError:
    pass
sys.stdout.write(last)
' "$transcript" 2>/dev/null)
    fi
  fi
fi

# Covers both Antigravity CLI (read_file / write_file / edit_file / run_command) and the old IDE names
claude_input=$(printf '%s' "$input" | jq -c \
  --arg ev "$effective_event" \
  --arg last_msg "$last_msg" \
  --argjson stop_active "$stop_active" '
  def pick($ks): . as $a | [$ks[] | $a[.] | select(. != null)] | first // null;
  (.toolCall.name // (if $ev == "PreToolUse" then error("no tool name") else "" end)) as $n
  | (.toolCall.args // {}) as $a
  | {
      session_id: (.conversationId // ""),
      transcript_path: (.transcriptPath // ""),
      cwd: (.cwd // (.workspacePaths // [])[0] // ""),
      hook_event_name: (if $ev == "StopFailure" then "StopFailure" else (.hookEventName // $ev) end),
      error: (.error // ""),
      stop_hook_active: $stop_active,
      last_assistant_message: $last_msg,
      tool_name: (
        if $n == "run_command" then "Bash"
        elif ($n == "write_file" or $n == "write_to_file") then "Write"
        elif ($n == "edit_file" or $n == "replace_file_content" or $n == "multi_replace_file_content") then "Edit"
        elif ($n == "read_file" or $n == "view_file") then "Read"
        else $n end),
      tool_input: (
        if $n == "run_command" then {command: ($a.CommandLine // error("no command line"))}
        else {
          file_path: ($a | pick(["Path", "TargetFile", "AbsolutePath", "FilePath", "file_path", "path"])),
          content: ($a | pick(["Content", "CodeContent", "content"])),
          old_string: ($a | pick(["Target", "TargetContent", "old_string"])),
          new_string: ($a | pick(["Replacement", "ReplacementContent", "new_string"]))
        } | with_entries(select(.value != null))
        end)
    }' 2>/dev/null) && [ -n "$claude_input" ] || unchecked "got input that could not be converted"

out_file=$(mktemp)
err_file=$(mktemp)
trap 'rm -f "$out_file" "$err_file"' EXIT
dir=$(printf '%s' "$claude_input" | jq -r '.cwd // empty')
[ -d "$dir" ] || dir=/
# agy does not read the settings of the repo it works in, so have relay-target-repo-hooks.sh cover that repo.
# This reaches Bash only: Read / Edit deny rules and other tools' hooks of that repo do not apply in agy.
(cd "$dir" && printf '%s' "$claude_input" |
  RELAY_STARTING_REPO=1 CLAUDE_PROJECT_DIR="$dir" "$script" "$@" >"$out_file" 2>"$err_file")
rc=$?

case "$event" in
  PreToolUse)
    # Don't forward a Claude-side allow to agy; only deny / ask are returned explicitly
    decision=$(jq -r '.hookSpecificOutput.permissionDecision // empty' "$out_file" 2>/dev/null)
    reason=$(jq -r '.hookSpecificOutput.permissionDecisionReason // .reason // empty' "$out_file" 2>/dev/null)
    if [ "$rc" -eq 2 ]; then
      decision=deny
      reason=$(cat "$err_file")
    elif [ "$rc" -ne 0 ]; then
      unchecked "failed"
    fi
    case "$decision" in
      deny | ask)
        jq -nc --arg d "$decision" --arg r "$reason" '{decision: $d, reason: $r}' || unchecked "gave a verdict that could not be passed on"
        exit 0
        ;;
    esac
    neutral
    ;;
  PostToolUse)
    # PostToolUse has no channel back to the model, so queue failures and notes and return them in PostInvocation
    note=""
    if [ "$rc" -eq 2 ]; then
      note=$(cat "$err_file")
    else
      note=$(jq -r '.hookSpecificOutput.additionalContext // empty' "$out_file" 2>/dev/null)
    fi
    if [ -n "$note" ]; then
      mkdir -p "$state/pending" 2>/dev/null
      printf '%s\n' "$note" >>"$state/pending/${conv_id}.txt"
    fi
    neutral
    ;;
  SessionStart | PreInvocation)
    ctx=$(jq -r '.hookSpecificOutput.additionalContext // empty' "$out_file" 2>/dev/null)
    [ -n "$ctx" ] || ctx=$(cat "$out_file")
    [ -n "$ctx" ] || neutral
    jq -nc --arg c "$ctx" '{injectSteps: [{systemMessage: {systemMessage: $c}}]}'
    exit 0
    ;;
  Stop)
    decision=$(jq -r '.decision // empty' "$out_file" 2>/dev/null)
    reason=$(jq -r '.reason // empty' "$out_file" 2>/dev/null)
    if [ "$decision" = block ]; then
      mkdir -p "$state/stop-active" 2>/dev/null
      : >"$stop_flag"
      jq -nc --arg r "$reason" '{decision: "continue", reason: $r}'
      exit 0
    fi
    neutral
    ;;
  *)
    neutral
    ;;
esac
