#!/usr/bin/env bash
# PreToolUse hook (Write): check that a new SKILL.md follows the fleet's conventions.
#
# The aim is to get skills that follow the conventions, not to force going through a particular
# tool. Requiring a skill-creator call would block conforming skills in environments that run
# without that plugin installed, so the content is checked rather than the route.
#
# Only new files created by Write are checked. Changes to an existing SKILL.md go through Edit.
# Writes through the shell (cat > SKILL.md etc.) bypass Write and this check, so Bash is checked too.
# stdin can be read only once, so take it all first and extract fields from it
payload=$(cat)
tool_name=$(printf '%s' "$payload" | jq -r '.tool_name // ""')
file_path=$(printf '%s' "$payload" | jq -r '.tool_input.file_path // ""')
content=$(printf '%s' "$payload" | jq -r '.tool_input.content // ""')

decide() {
  jq -n --arg d "$1" --arg reason "$2" '{
    hookSpecificOutput: {
      hookEventName: "PreToolUse",
      permissionDecision: $d,
      permissionDecisionReason: $reason
    }
  }'
  exit 0
}
deny() { decide deny "$1"; }

if [ "$tool_name" = "Bash" ]; then
  cmd=$(printf '%s' "$payload" | jq -r '.tool_input.command // ""')
  case "$cmd" in *SKILL.md*) ;; *) exit 0 ;; esac
  # Only a write destination counts: a redirect target, a tee argument, or the last argument of cp / mv / install.
  # Reads, copies from a SKILL.md, quoted text and heredoc bodies pass. Exit 3 means a write was found.
  printf '%s' "$cmd" | python3 -c '
import re, shlex, sys

lines, delim = [], None
for line in sys.stdin.read().split("\n"):
    if delim is not None:
        if line.strip("\t") == delim:
            delim = None
        continue
    lines.append(line)
    m = re.search(r"(?<!<)<<-?[ \t]*[\"\x27]?(\w+)", line)
    if m:
        delim = m.group(1)

lexer = shlex.shlex(" ; ".join(lines), posix=True, punctuation_chars=";&|()<>`")
lexer.whitespace_split = True
lexer.commenters = ""
try:
    tokens = list(lexer)
except ValueError:
    sys.exit(0)

def is_skill(word):
    return word.rsplit("/", 1)[-1] == "SKILL.md"

def writes(words):
    while words and (words[0] in ("sudo", "env") or re.match(r"\w+=", words[0])):
        words = words[1:]
    if not words:
        return False
    verb = words[0].rsplit("/", 1)[-1]
    if verb == "tee":
        return any(map(is_skill, words[1:]))
    return verb in ("cp", "mv", "install") and is_skill(words[-1])

words, redirect = [], None
for t in tokens + [";"]:
    if redirect is not None:
        if ">" in redirect and is_skill(t):
            sys.exit(3)
        redirect = None
    elif set(t) <= set("<>&|") and set(t) & set("<>"):
        redirect = t
        if words and words[-1].isdigit():
            words.pop()
    elif set(t) <= set(";&|()`"):
        if writes(words):
            sys.exit(3)
        words = []
    else:
        words.append(t)
sys.exit(0)
'
  case $? in 0) exit 0 ;; 3) ;; *) exit 1 ;; esac
  deny "$(cat <<'EOF'
Do not create or overwrite SKILL.md through the shell. Use the Write / Edit tools.

A PreToolUse hook checks where a skill is placed (global = ~/dotfiles/.claude/skills/, or
repo-local) and its frontmatter. Writes through the shell bypass that check, so rule
violations and files created directly in ~/.claude/skills/ would go unnoticed.
EOF
)"
fi

case "$file_path" in
  */SKILL.md|SKILL.md) ;;
  *) exit 0 ;;
esac

# home-manager overwrites ~/.claude/skills/ from ~/dotfiles/.claude/skills/ on every rebuild;
# it is not the source (anything written directly there disappears on the next rebuild).
# Deny creating new files here, so that they are created on the source side.
case "$file_path" in
  "$HOME"/.claude/skills/*)
    deny "$(cat <<'EOF'
Do not create files directly in ~/.claude/skills/. home-manager replaces it from
~/dotfiles/.claude/skills/ on every rebuild; it is not the source, and anything written
there disappears on the next rebuild.

For a skill used across repos, create ~/dotfiles/.claude/skills/<name>/SKILL.md.
For a repo-specific skill, create .claude/skills/<name>/SKILL.md in that repo.
EOF
)"
    ;;
esac

# Overwriting an existing file is out of scope
if [ -f "$file_path" ]; then
  exit 0
fi

# Extract the frontmatter (from the leading --- to the next ---)
frontmatter=$(printf '%s\n' "$content" | awk '
  NR==1 && $0=="---" { inside=1; next }
  inside && $0=="---" { exit }
  inside { print }
')

if [ -z "$frontmatter" ]; then
  deny "SKILL.md has no YAML frontmatter. Start it with name / description between --- lines."
fi

printf '%s\n' "$frontmatter" | grep -q '^name:' \
  || deny "The frontmatter has no name:. Write the skill name, matching the directory name."

printf '%s\n' "$frontmatter" | grep -q '^description:' \
  || deny "The frontmatter has no description:. Say what the skill does and when to use it; this decides when it triggers."

exit 0
