#!/usr/bin/env bash
# SessionStart hook: delete merged claude/* branches and worktrees, and update main.
#
# i()'s _aiagent_reap does this cleanup, but it only runs when i() is reopened, so after a
# merge the branch, worktree and stale main stay behind. Call the same function every time a
# session opens. To keep a single definition of the logic, source aiagent.sh and use its function.
#
# Acts only while the original checkout is on main (_aiagent_reap does nothing otherwise).
# A session opened in a Builder's worktree does not delete its own branch.
# Covers only the repos i() spans (AIAGENT_REPO_ROOTS); other repos are not touched.
set -u

dir="${CLAUDE_PROJECT_DIR:-$PWD}"
funcs="${AIAGENT_FUNCS:-$HOME/dotfiles-public/home-manager/modules/zsh/functions/aiagent.sh}"
[ -r "$funcs" ] || exit 0
command -v zsh >/dev/null 2>&1 || exit 0
command -v gh >/dev/null 2>&1 || exit 0

# Do not let gh and fetch stall startup when there is no network
perl -e 'alarm shift; exec @ARGV' 40 zsh -c '
  source "$1" || exit 0
  cd "$2" 2>/dev/null || exit 0
  root=$(git rev-parse --show-toplevel 2>/dev/null) || exit 0
  (( ${${(f)"$(_aiagent_repos)"}[(Ie)$root]} )) || exit 0
  [[ -n "$(git for-each-ref --format=x "refs/heads/claude/*")" ]] || exit 0
  _aiagent_reap && (( REPLY )) && _aiagent_pull_main >/dev/null
' _ "$funcs" "$dir" 2>&1 | sed 's/^/reap-merged-branches: /'
