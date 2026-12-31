#!/usr/bin/env bash
# PreToolUse hook (Bash): apply a repo's PreToolUse hooks and deny rules to commands that point at a repo
# other than the one the session started in.
#
# Claude Code reads only the .claude/settings.json of the starting repo, so writing to another repo with cd or
# git -C runs neither that repo's hooks (push, merge, secret watchers etc.) nor its deny rules. Cross-repo work
# is common, so this hook calls the target repo's own guards. If rules were copied into the global config
# one by one, rules that a repo adds would not apply across repos.
#
# How the target is found: `cd <dir>` / `git -C <dir>` / `-R|--repo <owner>/<repo>` / `repos/<owner>/<repo>` /
# `github.com/<owner>/<repo>`, also inside `bash -c`, subshells and so on (lib/shell_segments.py). owner/repo maps to the clone among ~/github-*/<repo> whose origin points at it.
# Nothing happens if the target is the starting repo (worktrees included) or has no .claude/settings.json.
# Commands that cannot be resolved (paths built from variables etc.) pass. This layer is not exhaustive; it
# catches the forms commonly typed across repos.
#
# With RELAY_STARTING_REPO set, the starting repo is covered too, for a harness that does not read its settings
# (Antigravity CLI, through agy-hook-adapter.sh). Only Bash is covered: Read / Edit deny rules and the hooks
# of other tools in that repo still do not apply there.
set -u

# A target repo may relay too. The outermost call already covers every target in the command, and relaying again
# from a target would make two repos named in one command call each other endlessly.
[ -z "${RELAY_TARGET_REPO_HOOKS:-}" ] || exit 0
export RELAY_TARGET_REPO_HOOKS=1

input=$(cat)
# Most commands stop here without starting another process
if [ -z "${RELAY_STARTING_REPO:-}" ]; then
  case "$input" in *cd* | *pushd* | *-C* | *--git-dir* | *--work-tree* | *-R* | *--repo* | *repos/* | *github.com*) ;; *) exit 0 ;; esac
fi

# The exit status of Python is the status of this hook, so a crash is not taken for a pass
printf '%s' "$input" | python3 -c '
import fnmatch, glob, json, os, re, shlex, subprocess, sys
sys.path.insert(0, sys.argv[1])
from shell_segments import Parser, git_call, parse

d = json.load(sys.stdin)
if d.get("tool_name") != "Bash":
    sys.exit(0)
cmd = (d.get("tool_input") or {}).get("command") or ""
cwd = d.get("cwd") or os.getcwd()
home = os.path.expanduser("~")
commands = parse(cmd, cwd)

def drop_bodies(s):
    # Heredoc bodies are data, so drop them (merely writing git push in a PR body must not match)
    lines, delim, strip = [], None, False
    for line in s.split("\n"):
        if delim is not None:
            if (line.lstrip("\t") if strip else line) == delim:
                delim = None
            continue
        lines.append(line)
        for m in re.finditer(r"(?<!<)<<(-?)[ \t]*[\"\x27]?([A-Za-z_][A-Za-z0-9_]*)[\"\x27]?", line):
            strip, delim = m.group(1) == "-", m.group(2)
    return "\n".join(lines)

text = drop_bodies(cmd)
# What each command runs as. A rule such as `git push *` also has to match `git -C <dir> push`
plain = []
for seg in filter(lambda seg: seg.words, commands):
    call = git_call(seg)
    forms = [seg.words, [seg.name, *seg.words[1:]]] + ([["git", call[1], *call[2]]] if call else [])
    plain += [drop_bodies(" ".join(words)) for words in forms]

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

def answer(decision, reason, starting):
    if not starting:
        reason += (" The rules of the target repo also apply to sessions started in another repo. Read the CLAUDE.md of that"
                   " repo for its procedure, and open a session there if needed.")
    print(json.dumps({"hookSpecificOutput": {"hookEventName": "PreToolUse", "permissionDecision": decision,
                                             "permissionDecisionReason": reason}}, ensure_ascii=False))
    sys.exit(0)

targets = []
for seg in commands:
    if seg.name in ("cd", "pushd"):
        where = seg.where.copy()
        Parser.change_dir(seg, where)
    else:
        where = (git_call(seg) or [seg.where])[0]
    if where.dir != seg.dir:
        t = repo_of(where.dir)
        if t:
            targets.append(t)
# The text is searched as well, for a cd or git behind a runner that the library does not know (`nix develop -c`)
for m in re.finditer(r"(?:^|[;&|(\n]\s*)cd\s+([^\s;&|)]+)|git\s+-C\s+([^\s;&|]+)", text):
    t = repo_of(m.group(1) or m.group(2))
    if t:
        targets.append(t)
for m in re.finditer(r"(?:-R|--repo)[\s=]+([\w.-]+)/([\w.-]+)|repos/([\w.-]+)/([\w.-]+)|github\.com[/:]([\w.-]+)/([\w.-]+?)(?:\.git)?(?=[/\s\"\x27]|$)", "\n".join([text, *plain])):
    g = [x for x in m.groups() if x]
    t = clone_of(g[0], g[1])
    if t:
        targets.append(t)

if not targets and not os.environ.get("RELAY_STARTING_REPO"):
    sys.exit(0)
here = repo_of(os.environ.get("CLAUDE_PROJECT_DIR") or cwd)
here_common = here[1] if here else None
dotfiles = os.path.join(os.path.realpath(home), "dotfiles", ".git")
# Repo settings run commands, so only trusted clones of the user count
if here and os.environ.get("RELAY_STARTING_REPO") and re.match(
        r"(dotfiles$|github-(?!clone/)[^/]+/.)", os.path.relpath(os.path.realpath(here[0]), os.path.realpath(home))):
    targets.insert(0, here)
else:
    here = None

def segments(s):
    # Split on separators outside quotes and apply the deny prefix match per segment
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

# The text as typed counts too, because a rule may name what the library removes or resolves (sudo, ~, a redirect)
candidates = segments(text) + plain

ask = None
seen = set()
for top, common, path in targets:
    starting = common == here_common
    if starting and not here or common in seen:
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
        for seg in candidates:
            if fnmatch.fnmatchcase(seg, pat) or (pat.endswith(":*") and seg.startswith(pat[:-2])):
                answer("deny", f"[{name}] denied by the settings.json of this repo ({rule}).", starting)

    # The hooks of ~/dotfiles are the global ones, which already run on every call
    if starting and common == dotfiles:
        continue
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
            decision = reason = None
            if r.returncode == 2:
                decision, reason = "deny", r.stderr
            elif r.returncode == 0 and r.stdout.strip().startswith("{"):
                try:
                    o = json.loads(r.stdout).get("hookSpecificOutput") or {}
                except ValueError:
                    o = {}
                decision, reason = o.get("permissionDecision"), o.get("permissionDecisionReason")
            if decision in ("deny", "ask"):
                hook = os.path.basename(h["command"].split()[0])
                reason = " ".join((reason or "").split()) or "(no reason given)"
                if decision == "deny":
                    answer("deny", f"[{name}] blocked by {hook}, a hook of this repo: {reason}", starting)
                ask = ask or (f"[{name}] {hook}, a hook of this repo, asks: {reason}", starting)
if ask:
    answer("ask", *ask)
' "${0%/*}/lib"
