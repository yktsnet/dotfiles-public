#!/usr/bin/env bash
# Check that _aiagent_wt_clean in aiagent.sh reports a worktree with no uncommitted changes as
# removable, and fails without removing it when changes remain.
#
#   bash .claude/hooks/tests/aiagent-wt-clean.test.sh
SRC="${1:-$(dirname "$0")/../../../home-manager/modules/zsh/functions/aiagent.sh}"
SRC=$(cd "$(dirname "$SRC")" && pwd)/$(basename "$SRC")
fails=0
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

wt="$work/wt"
git init -q "$wt"

run() {
  zsh -c '
    source "$1"
    _aiagent_wt_clean "$2"
    print -r -- "rc=$?"
  ' _ "$SRC" "$wt" 2>&1
}

check() { # check <name> <string the output must contain>
  if printf '%s' "$out" | grep -qF -- "$2"; then printf 'ok   %s\n' "$1"; else printf 'FAIL %s\n' "$1"; printf '%s\n' "$out"; fails=$((fails + 1)); fi
}

out=$(run)
check "removable without uncommitted changes" "rc=0"

printf 'x\n' >"$wt/dirty.txt"
out=$(run)
check "not removed with uncommitted changes" "rc=1"
check "shows the remaining changes" "dirty.txt"

if [ "$fails" -eq 0 ]; then
  echo "all passed"
else
  echo "failed: ${fails}"
  exit 1
fi
