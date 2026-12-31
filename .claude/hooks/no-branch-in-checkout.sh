#!/usr/bin/env bash
# PreToolUse hook (Bash): deny creating or switching branches in the original checkout.
# If two sessions create branches in the same checkout, a switch carries one session's uncommitted changes
# onto the other's branch, where they end up in its commits. Do branch work in your own worktree.
# Allowed: switch / checkout back to main, checkout that restores files (with --, an existing path,
# or several positional arguments), switching inside a worktree, git worktree add, and switching
# a worktree pointed to with -C.
# lib/shell_segments.py lists the commands and the directory each one runs in.
set -u

input=$(cat)
# Most commands stop here without starting another process
case "$input" in *switch* | *checkout*) ;; *) exit 0 ;; esac

# In the original checkout, git-dir equals git-common-dir. In a worktree git-dir is
# .git/worktrees/<name>, apart from common-dir. The directory checked is the input's cwd
# (followed through -C and cd if present). CLAUDE_PROJECT_DIR keeps pointing at the original
# checkout even after moving with EnterWorktree, so it is not used.
reason=$(printf '%s' "$input" | python3 -c '
import json, os, subprocess, sys
sys.path.insert(0, sys.argv[1])
from shell_segments import git_call, parse

d = json.load(sys.stdin)
cmd = d.get("tool_input", {}).get("command", "")

def git(where, *args):
    r = subprocess.run(["git", "-C", where, *args], capture_output=True, text=True)
    return r.returncode, r.stdout.strip()

def in_checkout(where):
    rc, gd = git(where, "rev-parse", "--path-format=absolute", "--git-dir")
    if rc != 0:
        return False
    _, cd = git(where, "rev-parse", "--path-format=absolute", "--git-common-dir")
    return gd == cd

def step(where, path):
    return os.path.join(where, os.path.expanduser(path))

def has(a, names, shorts):
    return a in names or any(a.startswith(s) for s in shorts) or any(a.startswith(n + "=") for n in names if n.startswith("--"))

def moves(sub, args, where):
    if sub == "switch":
        if any(has(a, ("-c", "-C", "--create", "--force-create", "-d", "--detach", "--orphan"), ("-c", "-C")) for a in args):
            return True
        pos = [a for a in args if not a.startswith("-")]
        return "-" in args or (bool(pos) and pos[0] != "main")
    if any(has(a, ("--orphan", "--detach", "--track", "-t"), ("-b", "-B")) for a in args if a != "--"):
        return True
    if "--" in args:
        return False
    pos = [a for a in args if not a.startswith("-")]
    if "-" in args:
        return True
    if not pos or pos[0] == "main" or len(pos) > 1:
        return False
    if os.path.exists(step(where, pos[0])):
        return False
    rc, _ = git(where, "rev-parse", "--verify", "-q", pos[0] + "^{commit}")
    if rc == 0:
        return True
    # With no local branch of that name but a remote-tracking one, checkout creates it and switches
    _, refs = git(where, "for-each-ref", "--format=%(refname)", "refs/remotes")
    return any(r.split("/", 3)[-1] == pos[0] for r in refs.split())

for seg in parse(cmd, d.get("cwd") or ""):
    call = git_call(seg)
    if not call or call[1] not in ("switch", "checkout"):
        continue
    where = call[0].dir
    if not where or not in_checkout(where):
        continue
    if moves(call[1], call[2], where):
        print(" ".join(" ".join(seg.words).split()))
        break
' "${0%/*}/lib" 2>/dev/null)
status=$?

deny() {
  jq -n --arg r "$1" '{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "deny", permissionDecisionReason: $r}}'
  exit 0
}

# Do not let it pass when it cannot be parsed: passing without a verdict would defeat the barrier.
if [ $status -ne 0 ]; then
  deny "The hook could not parse the input, so the command is blocked. Split it into simple commands, one git switch / git checkout each, and run them again."
fi
[ -z "$reason" ] && exit 0

deny "Do not create or switch branches in the original checkout (${reason}). When two sessions switch in the same checkout, uncommitted changes are carried into each other's branch.
- New work: create a worktree with git worktree add .claude/worktrees/<name> -b <branch> origin/main and work inside it. First check git worktree list and the open PRs for the same topic.
- Continuing an existing branch: git worktree add .claude/worktrees/<name> <existing-branch>
- Going back to main with git switch main is allowed. To restore files, use git restore <path>."
