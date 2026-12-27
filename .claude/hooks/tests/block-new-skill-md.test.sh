#!/usr/bin/env bash
# Feed Bash commands and Write payloads to block-new-skill-md.sh and check the deny / silent verdict.
#
#   bash .claude/hooks/tests/block-new-skill-md.test.sh
HOOK="$(cd "$(dirname "$0")/.." && pwd)/block-new-skill-md.sh"
fails=0

verdict() { # verdict <expected deny|silent> <label>, payload on stdin
  local got=silent
  bash "$HOOK" | grep -q '"permissionDecision": *"deny"' && got=deny
  [ "$got" = "$1" ] && return
  printf 'FAIL want=%s got=%s  %s\n' "$1" "$got" "$2"
  fails=$((fails + 1))
}
check() { verdict "$1" "$2" < <(jq -n --arg c "$2" '{tool_name:"Bash",tool_input:{command:$c}}'); }
write() {
  verdict "$1" "Write $2" < <(jq -n --arg p "$2" --arg c "$3" '{tool_name:"Write",tool_input:{file_path:$p,content:$c}}')
}

# Writes through the shell
check deny 'cat > .claude/skills/x/SKILL.md <<EOF
body
EOF'
check deny 'cat <<EOF >> .claude/skills/x/SKILL.md
body
EOF'
check deny 'echo x > "a b/SKILL.md"'
check deny 'printf x | tee .claude/skills/x/SKILL.md'
check deny 'printf x | tee -a a.md .claude/skills/x/SKILL.md >/dev/null'
check deny 'cp /tmp/draft.md .claude/skills/x/SKILL.md'
check deny 'cp /tmp/draft.md "$D/x/SKILL.md"'
check deny 'cd repo && mv draft.md x/SKILL.md && git add -A'
check deny 'cp ~/a/SKILL.md b/SKILL.md; ls'

# Reads, and SKILL.md as the source
check silent 'grep -n "task-work <N>" .claude/skills/x/SKILL.md | head'
check silent 'cp .claude/skills/x/SKILL.md /tmp/old.md; git rm -q .claude/skills/x/SKILL.md'
check silent 'cat x/SKILL.md > /tmp/copy.md'
check silent 'grep -c x a/SKILL.md 2>/dev/null'
check silent 'sed -n 1,5p guarantee-audit/SKILL.md'
# SKILL.md only named in data
check silent 'cat > CLAUDE.md <<EOF
<a> is described in .claude/skills/x/SKILL.md
cp a SKILL.md
EOF'
check silent 'git commit -m "a -> b in SKILL.md"'

# New files through Write
frontmatter=$(printf -- '---\nname: x\ndescription: y\n---\n')
write deny /nonexistent/x/SKILL.md 'no frontmatter'
write silent /nonexistent/x/SKILL.md "$frontmatter"
write deny "$HOME/.claude/skills/new-one/SKILL.md" "$frontmatter"

[ "$fails" -eq 0 ] || { echo "$fails failed"; exit 1; }
echo "all passed"
