#!/usr/bin/env bash
# PreToolUse hook (Bash): apply the target repo's PreToolUse hooks and deny rules to commands aimed at a repo other than the one launched.
#
# Claude Code reads only the .claude/settings.json of the launched repo, so writing to another repo
# via cd or git -C runs neither that repo's hooks (guards on push, merge, secrets etc.) nor its deny.
# Cross-repo work is common, so this hook calls the target repo's own guards. If rules were copied into the
# global config one by one, rules that a repo adds would not apply across repos.
#
# Finding the target: `cd <dir>` / `git -C <dir>` / `-R|--repo <owner>/<repo>` / `repos/<owner>/<repo>` /
# `github.com/<owner>/<repo>`. owner/repo resolves to the clone among ~/github-*/<repo> whose origin points at it.
# Does nothing if the target is the launched repo (worktrees included) or has no .claude/settings.json.
# Commands whose target cannot be determined (paths built from variables etc.) pass. This is not exhaustive; it picks up the forms usually typed across repos.
set -u

# A target repo may relay too. The outermost call already covers every target in the command, and relaying again
# from a target would make two repos named in one command call each other endlessly.
[ -z "${RELAY_TARGET_REPO_HOOKS:-}" ] || exit 0
export RELAY_TARGET_REPO_HOOKS=1

input=$(cat)

printf '%s' "$input" | python3 -c '
import fnmatch, glob, json, os, re, shlex, subprocess, sys

d = json.load(sys.stdin)
if d.get("tool_name") != "Bash":
    sys.exit(0)
cmd = d.get("tool_input", {}).get("command", "")
cwd = d.get("cwd") or os.getcwd()
home = os.path.expanduser("~")

# Heredoc bodies are data, so remove them (merely writing git push in a PR body does not match)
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

def git(dirpath, *args):
    r = subprocess.run(["git", "-C", dirpath, *args], capture_output=True, text=True)
    return r.stdout.strip() if r.returncode == 0 else ""

def repo_of(path):
    path = os.path.expanduser(path.replace("$HOME", home))
    if not os.path.isabs(path):
        path = os.path.join(cwd, path)
    if not os.path.isdir(path):
        return None
    top = git(path, "rev-parse", "--show-toplevel")
    common = git(path, "rev-parse", "--path-format=absolute", "--git-common-dir")
    return (top, common, path) if top and common else None

def clone_of(owner, name):
    for p in sorted(glob.glob(os.path.join(home, "github-*", name))):
        if os.path.isdir(p) and re.search(r"[:/]" + re.escape(owner) + "/" + re.escape(name) + r"(\.git)?$",
                                          git(p, "remote", "get-url", "origin"), re.I):
            return repo_of(p)
    return None

targets = []
for m in re.finditer(r"(?:^|[;&|(\n]\s*)cd\s+([^\s;&|)]+)|git\s+-C\s+([^\s;&|]+)", text):
    t = repo_of(m.group(1) or m.group(2))
    if t:
        targets.append(t)
for m in re.finditer(r"(?:-R|--repo)[\s=]+([\w.-]+)/([\w.-]+)|repos/([\w.-]+)/([\w.-]+)|github\.com[/:]([\w.-]+)/([\w.-]+?)(?:\.git)?(?=[/\s\"\x27]|$)", text):
    g = [x for x in m.groups() if x]
    t = clone_of(g[0], g[1])
    if t:
        targets.append(t)

here = repo_of(os.environ.get("CLAUDE_PROJECT_DIR") or cwd)
here_common = here[1] if here else None

def segments(s):
    # Split on separators outside quotes and apply the deny prefix match to each segment
    out, buf, q = [], [], None
    for c in s:
        if q:
            buf.append(c)
            if c == q:
                q = None
        elif c in "\"\x27":
            q = c
            buf.append(c)
        elif c in ";&|\n":
            out.append("".join(buf).strip())
            buf = []
        else:
            buf.append(c)
    out.append("".join(buf).strip())
    return [x for x in out if x]

seen = set()
for top, common, path in targets:
    if common == here_common or common in seen:
        continue
    seen.add(common)
    try:
        conf = json.load(open(os.path.join(top, ".claude", "settings.json")))
    except (OSError, ValueError):
        continue
    name = os.path.basename(top)

    for rule in conf.get("permissions", {}).get("deny", []):
        m = re.fullmatch(r"Bash\((.*)\)", rule)
        if not m:
            continue
        pat = m.group(1)
        for seg in segments(text):
            if fnmatch.fnmatchcase(seg, pat) or (pat.endswith(":*") and seg.startswith(pat[:-2])):
                print(f"D\t[{name}] denied by the settings.json of this repo ({rule}).")
                sys.exit(0)

    payload = dict(d, cwd=path)
    env = dict(os.environ, CLAUDE_PROJECT_DIR=top)
    for entry in conf.get("hooks", {}).get("PreToolUse", []):
        matcher = entry.get("matcher") or "*"
        if matcher != "*" and not re.fullmatch(matcher, "Bash"):
            continue
        for h in entry.get("hooks", []):
            if h.get("type") != "command":
                continue
            c = h["command"].replace("$CLAUDE_PROJECT_DIR", shlex.quote(top)).replace("${CLAUDE_PROJECT_DIR}", shlex.quote(top))
            try:
                r = subprocess.run(c, shell=True, input=json.dumps(payload), capture_output=True, text=True,
                                   cwd=path, env=env, timeout=h.get("timeout", 10))
            except subprocess.TimeoutExpired:
                continue
            reason = None
            if r.returncode == 2:
                reason = r.stderr.strip() or "(no reason given)"
            elif r.returncode == 0 and r.stdout.strip().startswith("{"):
                try:
                    o = json.loads(r.stdout).get("hookSpecificOutput", {})
                except ValueError:
                    o = {}
                if o.get("permissionDecision") == "deny":
                    reason = o.get("permissionDecisionReason", "(no reason given)")
            if reason:
                hook = os.path.basename(h["command"].split()[0])
                reason = " ".join(reason.split())
                print(f"D\t[{name}] blocked by {hook}, a hook of this repo: {reason}")
                sys.exit(0)
' | {
  IFS= read -r verdict || exit 0
  case "$verdict" in
    D*)
      reason="${verdict#*$'\t'}"
      python3 -c 'import json,sys; print(json.dumps({"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":sys.argv[1]+" The rules of the target repo also apply to sessions started in another repo. Read the CLAUDE.md of that repo for its procedure, and open a session there if needed."}}, ensure_ascii=False))' "$reason"
      ;;
  esac
}
exit 0
