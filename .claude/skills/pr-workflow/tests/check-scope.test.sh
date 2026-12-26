#!/usr/bin/env bash
# Check that check-scope.sh correctly judges whether the branch's changes and the Issue's `対象` match, or what is missing or extra.
# Create a repo in a temp dir, set a ref standing in for origin/main, and run it.
#
#   bash .claude/skills/pr-workflow/tests/check-scope.test.sh
SCRIPT="${1:-$(dirname "$0")/../scripts/check-scope.sh}"
SCRIPT=$(cd "$(dirname "$SCRIPT")" && pwd)/$(basename "$SCRIPT")
fails=0
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@example.invalid
export GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@example.invalid

# Create a new repo and set the base commit as origin/main
newrepo() {
  repo="$work/r$((++n))"
  git init -q "$repo"
  git -C "$repo" config commit.gpgsign false
  printf 'base\n' >"$repo/base.txt"
  git -C "$repo" add -A
  git -C "$repo" commit -qm base
  git -C "$repo" update-ref refs/remotes/origin/main HEAD
  git -C "$repo" switch -qc work
}

put() { # put <path> : create a file and stage it
  mkdir -p "$repo/$(dirname "$1")"
  printf '%s\n' "$RANDOM" >"$repo/$1"
  git -C "$repo" add "$1"
}

issue() { # issue <body> : write the Issue file
  printf '%s\n' "$1" >"$work/issue.md"
}

run() { out=$(cd "$repo" && bash "$SCRIPT" "$work/issue.md" 2>&1); rc=$?; }

expect() { # expect <name> <expected rc> [strings the output must contain...]
  local name="$1" want="$2"
  shift 2
  local ok=1
  [ "$rc" -eq "$want" ] || ok=0
  local s
  for s in "$@"; do printf '%s' "$out" | grep -qF -- "$s" || ok=0; done
  if [ "$ok" -eq 1 ]; then printf 'ok   %s\n' "$name"; else printf 'FAIL %s (rc=%s)\n%s\n' "$name" "$rc" "$out"; fails=$((fails + 1)); fi
}

absent() { # absent <name> <string the output must not contain>
  if printf '%s' "$out" | grep -qF -- "$2"; then printf 'FAIL %s\n%s\n' "$1" "$out"; fails=$((fails + 1)); else printf 'ok   %s\n' "$1"; fi
}

# --- match ---
newrepo
put a.sh
put dir/b.md
issue $'対象: a.sh, dir/b.md\n内容: x'
run
expect "comma list on one line that matches: 0, silent" 0
[ -z "$out" ] && printf 'ok   %s\n' "no output on match" || { printf 'FAIL no output on match\n%s\n' "$out"; fails=$((fails + 1)); }

issue $'対象:\n- a.sh\n- dir/b.md\n内容: x'
run
expect "bullet list that matches: 0" 0

issue $'対象: `a.sh`, `dir/b.md`\n内容: x'
run
expect "backticks are ignored" 0

issue $'対象: a.sh (新規), dir/b.md（削除）\n内容: x'
run
expect "notes after a path are ignored" 0

issue $'対象: a.sh (新規, 追記あり), dir/b.md\n内容: x'
run
expect "commas inside a note do not split" 0

issue $'対象:\n- a.sh（新規）\n- dir/b.md（「運用の前提」の説明, 補足）\n内容: x'
run
expect "notes in bullets (full-width parens, commas) are ignored" 0

# --- out-of-scope lines do not leak in ---
issue $'対象: a.sh, dir/b.md\n対象外: c.txt\n内容: x'
run
expect "paths on the out-of-scope line are not targets" 0

issue $'対象:\n- a.sh\n- dir/b.md\n対象外: c.txt\n内容: x'
run
expect "out-of-scope line right after bullets is not a target" 0

# --- missing ---
issue $'対象: a.sh, dir/b.md, extra-missing.txt\n内容: x'
run
expect "declared but unchanged path: non-zero, listed as missing" 1 "missing" "extra-missing.txt"
absent "no extra heading when only missing" "extra (changed"

# --- extra ---
issue $'対象: a.sh\n内容: x'
run
expect "undeclared change: non-zero, listed as extra" 1 "extra" "dir/b.md"
absent "no missing heading when only extra" "missing (declared"

# --- both ---
issue $'対象: a.sh, ghost.txt\n内容: x'
run
expect "missing and extra are listed separately" 1 "missing" "ghost.txt" "extra" "dir/b.md"

# --- deletion ---
newrepo
git -C "$repo" rm -q base.txt
issue $'対象: base.txt（削除）\n内容: x'
run
expect "deleted files are matched too" 0

# --- issues/ is not compared ---
newrepo
put a.sh
put issues/99_x.md
put issues/done/98_y.md
issue $'対象: a.sh\n内容: x'
run
expect "changes under issues/ are not compared" 0

# --- staged, committed, unstaged ---
newrepo
put a.sh
git -C "$repo" commit -qm c1
put dir/b.md
issue $'対象: a.sh, dir/b.md\n内容: x'
run
expect "sees both committed and staged" 0

printf 'dirty\n' >>"$repo/a.sh"
printf 'new\n' >"$repo/untracked.txt"
run
expect "ignores unstaged changes in the working tree" 0

# An unstaged change to a tracked file outside the targets is ignored
newrepo
put a.sh
printf 'dirty\n' >>"$repo/base.txt"
issue $'対象: a.sh\n内容: x'
run
expect "ignores unstaged changes to untargeted tracked files" 0

# --- the bullet block ends after the targets ---
newrepo
put a.sh
issue $'対象:\n- a.sh\n内容: x\n\n---\n\n### 保証\n- 新たに宣言する保証:\n  - foo bar\n- other.txt'
run
expect "a later bullet list is not counted as targets" 0

# --- compare from the fork point ---
newrepo
put a.sh
git -C "$repo" commit -qm c1
git -C "$repo" switch -q --detach origin/main
printf 'o\n' >"$repo/o.txt"
git -C "$repo" add o.txt
git -C "$repo" commit -qm advance
git -C "$repo" update-ref refs/remotes/origin/main HEAD
git -C "$repo" switch -q work
issue $'対象: a.sh\n内容: x'
run
expect "compares from the fork point even if origin/main has advanced" 0

# --- bad input ---
newrepo
issue $'内容: x'
run
expect "reports 2 when targets cannot be read" 2 "対象"

out=$(cd "$repo" && bash "$SCRIPT" "$work/none.md" 2>&1); rc=$?
expect "2 when the Issue file is missing" 2 "usage"

if [ "$fails" -eq 0 ]; then
  echo "all passed"
else
  echo "failed: ${fails}"
  exit 1
fi
