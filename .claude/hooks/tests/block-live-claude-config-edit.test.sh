#!/usr/bin/env bash
# Feed payloads to block-live-claude-config-edit.sh and check the deny / allow verdict.
# Nothing is actually written. If the verdict fires just because a deployed path appears
# somewhere, the `>` of a `<timestamp>` in a body is read as a redirect and even edits to the
# source side are denied. These cases pin down that class of false positives, and the matching misses.
#
#   bash .claude/hooks/tests/block-live-claude-config-edit.test.sh
HOOK="${1:-$(dirname "$0")/../block-live-claude-config-edit.sh}"
L="$HOME/.claude"          # deployed (Nix-managed; direct edits are denied)
D="/work/dotfiles-public/.claude" # source (may be edited)
fails=0

run() { # run <expected deny|allow> <description> <command>
  local want="$1" desc="$2" cmd="$3" got
  if jq -n --arg c "$cmd" '{tool_name:"Bash",tool_input:{command:$c}}' | bash "$HOOK" | grep -q '"deny"'; then got=deny; else got=allow; fi
  if [ "$got" = "$want" ]; then
    printf '  ok   %-5s %s\n' "$got" "$desc"
  else
    printf '  FAIL %-5s (want %s) %s\n' "$got" "$want" "$desc"; fails=$((fails + 1))
  fi
}

check() { # check <tool> <file_path> <expected>
  local got
  if jq -n --arg t "$1" --arg f "$2" '{tool_name:$t,tool_input:{file_path:$f}}' | bash "$HOOK" | grep -q '"deny"'; then got=deny; else got=allow; fi
  if [ "$got" = "$3" ]; then
    printf '  ok   %-5s %s %s\n' "$got" "$1" "$2"
  else
    printf '  FAIL %-5s (want %s) %s %s\n' "$got" "$3" "$1" "$2"; fails=$((fails + 1))
  fi
}

echo "== Bash: deny =="
run deny "overwrite settings.json by redirect" "echo x > $L/settings.json"
run deny "append redirect"                      "echo x >> $L/CLAUDE.md"
run deny "quoted redirect"              "echo x > \"$L/settings.json\""
run deny "redirect spelled with \$HOME"             'cat > "$HOME/.claude/settings.json" <<EOF
{}
EOF'
run deny "heredoc into the deployed dir"    "cat <<'EOF' > $L/hooks/new.sh
#!/bin/sh
EOF"
run deny "rewrite a hook with sed -i"             "sed -i 's/a/b/' $L/hooks/foo.sh"
run deny "perl -pi -e"                           "perl -pi -e 's/a/b/' $L/CLAUDE.md"
run deny "cp into skills"                   "cp /tmp/SKILL.md $L/skills/bar/SKILL.md"
run deny "copy with install"                        "install -Dm644 /tmp/x $L/hooks/x.sh"
run deny "replace with ln -sf"                     "ln -sf /tmp/x $L/skills/foo"
run deny "tee after a pipe"                        "cat /tmp/a | tee $L/settings.json"
run deny "make a directory in skills with mkdir"    "mkdir -p $L/skills/newskill"
run deny "redirect into agents/"                "echo x > $L/agents/new.md"
run deny "rm -rf in skills"               "rm -rf $L/skills/bar"
run deny "rm -rf after && (no trailing slash)" "cd /tmp && rm -rf $L/hooks"
run deny "delete via a heredoc fed to a shell"  "bash <<'EOF'
rm -rf $L/hooks
EOF"

echo "== Bash: allow =="
run allow "only read the deployed file"                     "cat $L/settings.json"
run allow "read with 2>/dev/null"           "cat $L/settings.json 2>/dev/null"
run allow "read the deployed file with head"                 "head -20 $L/settings.json"
run allow "ls the deployed dir"                          "ls $L/skills/"
run allow "find including the deployed dir"                    "find $L/skills -name SKILL.md"
run allow "deployed path as a grep argument"     "grep -rn '$L/hooks/' ."
run allow "diff deployed against source"                  "diff $L/settings.json $D/settings.json"
run allow "diff from deployed to source"           "diff -r $L/skills $D/skills"
run allow "edit the source with sed -i"               "sed -i 's/a/b/' $D/settings.json"
run allow "redirect into the source"                 "echo x > $D/hooks/foo.sh"
run allow "python with a deployed path in the body"      "python3 - <<'PY'
import pathlib
p = pathlib.Path('.claude/skills/sops-secrets/SKILL.md')
s = p.read_text()
s = s.replace('\`$L/hooks/foo.sh\` が残す', '例外はない')
p.write_text(s)
PY"
run allow "write a source doc that mentions the deployed dir"         "cat > $D/docs.md <<'EOF'
$L/hooks/ は home-manager が配る複製。install / cp / mv で直接触らない。
EOF"
run allow "commit message that mentions the deployed dir"       "git commit -F - <<'EOF'
fix(hooks): $L/hooks/ の複製を配り直す

rm -rf + cp でデプロイされるため、$L/settings.json は直接編集しない。
EOF"

echo "== Edit / Write =="
check Edit  "$L/settings.json"            deny
check Edit  "$L/CLAUDE.md"                deny
check Edit  "$L/hooks/x.sh"               deny
check Write "$L/skills/x/SKILL.md"        deny
check Edit  "$D/settings.json"            allow
check Write "$D/hooks/x.sh"               allow
check Edit  "$L/projects/foo/memory/x.md" allow
check Edit  "$L/agents/x.md"              deny

if [ "$fails" -eq 0 ]; then echo "all as expected"; else echo "FAIL: $fails"; fi
exit $((fails > 0))
