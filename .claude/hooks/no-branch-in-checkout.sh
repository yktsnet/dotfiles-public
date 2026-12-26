#!/usr/bin/env bash
# PreToolUse hook (Bash): deny creating or switching branches in the original checkout.
# When two sessions cut branches in the same checkout, uncommitted changes are carried by the
# switch into the other one's branch and end up in its commits. Branch work goes in your own worktree.
# Allowed: switch / checkout back to main, checkout that restores files (with --, an existing path,
# or several positional arguments), switching inside a worktree, git worktree add, and switching with -C pointing at a worktree.
# Matching is done on command positions. Quoted text and heredoc bodies are strings, not commands.
set -u

input=$(cat)

# Whether it is the original checkout is decided by git-dir equaling git-common-dir. In a worktree,
# git-dir is .git/worktrees/<name> and differs from common-dir. The directory to check comes from the
# input cwd (following -C and cd if present). CLAUDE_PROJECT_DIR keeps pointing at the original
# checkout even after moving with EnterWorktree, so it is not used.
reason=$(printf '%s' "$input" | python3 -c '
import json, os, re, shlex, subprocess, sys

d = json.load(sys.stdin)
cmd = d.get("tool_input", {}).get("command", "")
cwd = d.get("cwd") or ""

# Remove heredoc bodies
lines, delim, strip = [], None, False
for line in cmd.split("\n"):
    if delim is not None:
        if (line.lstrip("\t") if strip else line) == delim:
            delim = None
        continue
    lines.append(line)
    for m in re.finditer(r"(?<!<)<<(-?)[ \t]*[\"\x27]?([A-Za-z_][A-Za-z0-9_]*)[\"\x27]?", line):
        strip, delim = m.group(1) == "-", m.group(2)
text = "\n".join(lines)

# Split on separators outside quotes (; & | newline ( ) `). Separators inside quotes do not split
segs, buf, q, i = [], [], None, 0
while i < len(text):
    c = text[i]
    if c == "\\" and q != "\x27" and i + 1 < len(text):
        buf.append(text[i:i + 2])
        i += 2
        continue
    if q:
        if c == q:
            q = None
        buf.append(c)
    elif c in "\x27\"":
        q = c
        buf.append(c)
    elif c in ";&|\n()`":
        segs.append("".join(buf))
        buf = []
    else:
        buf.append(c)
    i += 1
segs.append("".join(buf))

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
    # With no local branch of that name but only a remote-tracking branch, checkout creates it and switches
    _, refs = git(where, "for-each-ref", "--format=%(refname)", "refs/remotes")
    return any(r.split("/", 3)[-1] == pos[0] for r in refs.split())

skip = ("{", "!", "command", "env", "exec", "time", "sudo")
for seg in segs:
    toks = shlex.split(seg)
    while toks and (toks[0] in skip or re.match(r"^\w+=", toks[0])):
        toks.pop(0)
    if not toks:
        continue
    if toks[0] in ("cd", "pushd") and len(toks) > 1 and not toks[1].startswith("-"):
        cwd = step(cwd, toks[1])
        continue
    if os.path.basename(toks[0]) != "git":
        continue
    toks.pop(0)
    where = cwd
    while toks and toks[0].startswith("-"):
        o = toks.pop(0)
        if o == "-C" and toks:
            where = step(where, toks.pop(0))
        elif o in ("-c", "--git-dir", "--work-tree", "--namespace", "--exec-path") and toks:
            toks.pop(0)
    if len(toks) < 1 or toks[0] not in ("switch", "checkout"):
        continue
    if not where or not in_checkout(where):
        continue
    if moves(toks[0], toks[1:], where):
        print(" ".join(seg.split()))
        break
' 2>/dev/null)
status=$?

deny() {
  jq -n --arg r "$1" '{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "deny", permissionDecisionReason: $r}}'
  exit 0
}

# Block when the input could not be parsed. Letting it through undecided would defeat the guard.
if [ $status -ne 0 ]; then
  case "$input" in
    *"git switch"*|*"git checkout"*|*"git -C"*) deny "The hook could not parse the input, so the command is blocked because it cannot be checked. Split it into simple commands, one git switch / git checkout each, and run them again." ;;
    *) exit 0 ;;
  esac
fi
[ -z "$reason" ] && exit 0

deny "Do not create or switch branches in the original checkout (${reason}). When two sessions switch in the same checkout, uncommitted changes are carried into each other's branch and get mixed.
- New work: create a worktree with git worktree add .claude/worktrees/<name> -b <branch> origin/main and work inside it. Before creating it, check with git worktree list and the open PRs that nothing is on the same topic.
- Continuing an existing branch: git worktree add .claude/worktrees/<name> <existing-branch>
- To just return to main, git switch main is allowed. To restore a file, use git restore <path>."
