#!/usr/bin/env bash
# Check that _aiagent_retire_wt in aiagent.sh cleans up the worktree by comparing the branch tip with the PR head.
# gh is replaced by a function that returns the PR state and head.
#
#   bash .claude/hooks/tests/aiagent-retire-wt.test.sh
SRC="${1:-$(dirname "$0")/../../../home-manager/modules/zsh/functions/aiagent.sh}"
SRC=$(cd "$(dirname "$SRC")" && pwd)/$(basename "$SRC")
fails=0
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

repo="$work/repo"
git init -q -b main "$repo"
git -C "$repo" -c user.name=t -c user.email=t@t commit -q --allow-empty -m init

# setup <name>: create a branch and worktree with no origin tracking branch
setup() {
  wt="$work/wt-$1"
  git -C "$repo" worktree add -q -b "claude/$1" "$wt" main
}

run() { # run <state> <head>
  (cd "$repo" && zsh -c '
    source "$1"
    gh() { printf "%s\t%s\n" "$GH_STATE" "$GH_HEAD"; }
    _aiagent_retire_wt "$2" "$3"
  ' _ "$SRC" "$wt" "$branch" 2>&1)
}

check() { # check <name> <exit code of the condition>
  if [ "$2" -eq 0 ]; then printf 'ok   %s\n' "$1"; else printf 'FAIL %s\n' "$1"; printf '%s\n' "$out"; fails=$((fails + 1)); fi
}

setup match; branch=claude/match
head=$(git -C "$repo" rev-parse "$branch")
out=$(GH_STATE=MERGED GH_HEAD=$head run)
[ ! -d "$wt" ]; check "removed when head matches, even without a tracking branch" $?

setup open; branch=claude/open
head=$(git -C "$repo" rev-parse "$branch")
out=$(GH_STATE=OPEN GH_HEAD=$head run)
[ ! -d "$wt" ]; check "removed when head matches, even if OPEN" $?

setup ahead; branch=claude/ahead
head=$(git -C "$repo" rev-parse "$branch")
git -C "$wt" -c user.name=t -c user.email=t@t commit -q --allow-empty -m extra
out=$(GH_STATE=OPEN GH_HEAD=$head run)
[ -d "$wt" ]; check "kept when there are commits not in head" $?
printf '%s' "$out" | grep -qF "has commits not in the PR."; check "prints why it was kept" $?

setup closed; branch=claude/closed
head=$(git -C "$repo" rev-parse "$branch")
out=$(GH_STATE=CLOSED GH_HEAD=$head run)
[ -d "$wt" ]; check "kept when CLOSED" $?

setup dirty; branch=claude/dirty
head=$(git -C "$repo" rev-parse "$branch")
printf 'x\n' >"$wt/dirty.txt"
out=$(GH_STATE=MERGED GH_HEAD=$head run)
[ -d "$wt" ]; check "kept when there are uncommitted changes" $?

setup nopr; branch=claude/nopr
out=$(cd "$repo" && zsh -c '
  source "$1"
  gh() { return 1; }
  _aiagent_retire_wt "$2" "$3"
' _ "$SRC" "$wt" "$branch" 2>&1)
[ -d "$wt" ]; check "kept when there is no PR" $?

# i moves to home before listing, even when the current directory has been deleted.
# A zsh started in a deleted directory sets PWD to ., so restore PWD to match the shell that was already open
gone="$work/gone"
mkdir "$gone"
out=$(cd "$gone" && rmdir "$gone" && HOME="$work" zsh -c '
  source "$1"
  _aiagent_reap_all() { print -r -- "pwd=$PWD"; }
  _aiagent_entries() { :; }
  _aiagent_status_all() { :; }
  PWD=$2
  i
' _ "$SRC" "$gone" 2>&1)
printf '%s' "$out" | grep -qxF "pwd=$work"; check "i moves to home when the current directory is gone" $?

git -C "$repo" rev-parse -q --verify claude/match >/dev/null; check "the branch is not deleted" $?

if [ "$fails" -eq 0 ]; then
  echo "all passed"
else
  echo "failed: ${fails}"
  exit 1
fi
