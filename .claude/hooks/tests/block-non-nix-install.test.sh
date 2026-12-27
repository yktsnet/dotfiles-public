#!/usr/bin/env bash
# Feed Bash commands to block-non-nix-install.sh and check the deny / silent verdict.
#
#   bash .claude/hooks/tests/block-non-nix-install.test.sh
HOOK="$(cd "$(dirname "$0")/.." && pwd)/block-non-nix-install.sh"
fails=0

check() { # check <expected deny|silent> <command>
  local got=silent
  jq -n --arg c "$2" '{tool_name:"Bash",tool_input:{command:$c}}' | bash "$HOOK" \
    | jq -e '.hookSpecificOutput.permissionDecision == "deny"' >/dev/null && got=deny
  [ "$got" = "$1" ] && return
  printf 'FAIL want=%s got=%s  %s\n' "$1" "$got" "$2"
  fails=$((fails + 1))
}

check deny 'pip install requests'
check deny '/tmp/venv/bin/pip install requests'
check deny 'python3 -m pip install requests'
check deny 'make setup && pip install requests'
check deny 'sudo npm install -g typescript'
check deny 'brew install jq'

# Text that only mentions an install, and dependencies declared by the repo
check silent 'git commit -m "document pip install"'
check silent 'pip list'
check silent 'npm install'
check silent 'nix run nixpkgs#jq -- --version'

[ "$fails" -eq 0 ] || { echo "$fails failed"; exit 1; }
echo "all passed"
