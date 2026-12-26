# y/N confirmation uses _confirm from menu.sh; the sed -i OS difference uses _sed_i from os.sh
# (common.nix loads both before this file).

# Return the issues/ directory at the repo root
_aiagent_get_issues_dirs() {
  local base_dir="$1"
  local git_root
  git_root=$(git -C "$base_dir" rev-parse --show-toplevel 2>/dev/null)
  echo "${git_root:-$base_dir}/issues"
}

# Make main follow origin/main.
# Assumed practice: local changes on main are only peripheral files such as Issue documents and settings,
# and code always reaches origin through claude/* branches and PRs. Under this assumption
#   - uncommitted changes may be stashed and restored with --autostash
#   - for conflicts between committed local changes and origin, origin (the state after squash merge) may win
# so the sync completes mechanically without waiting for a human.
# Editing the original repo's main directly while work goes on in a worktree is a legitimate use,
# so resolve automatically assuming main has diverged. If it gets stuck, suspect this code, not the practice.
_aiagent_pull_main() {
  emulate -L zsh

  if ! git fetch --prune origin; then
    echo "git fetch failed. Fix manually."
    return 1
  fi

  # If a draft issue file or the like ends up in the index as intent-to-add (empty blob) for some reason,
  # the premise "issue files on main are always untracked" (see _aiagent_run) breaks, and the following
  # git stash for autostash fails with "Entry not uptodate. Cannot merge.".
  # intent-to-add does not show in `git diff --cached` (git behavior), so detect entries whose XY column in
  # `git status --porcelain=v2` is ".A" (unchanged on the staged side, added only in the worktree) and return them to untracked.
  local f
  for f in "${(@f)$(git status --porcelain=v2 2>/dev/null | awk '$2==".A"{ sub(/^([^ ]+ +){8}/,""); print }')}"; do
    [[ -n "$f" ]] && git reset -- "$f" >/dev/null
  done

  # -X ours: "ours" during a rebase is the origin/main side. Conflict hunks take origin
  if ! git rebase --autostash -X ours origin/main; then
    git rebase --abort 2>/dev/null
    echo "Failed to sync main with origin/main. Fix manually:"
    git status --short
    return 1
  fi
}

# 00_template.md is the template placed in each issues/; it has status: draft but is not to be worked on.
# Include it in neither candidates nor counts
_aiagent_is_template() {
  [[ "${1:t}" == "00_template.md" ]]
}

_aiagent_issue_status() {
  head -n 15 "$1" 2>/dev/null | awk '/^status:/ { print $2; exit }'
}

# Ids listed in depends: that are not merged yet. An Issue is closed into done/ on the PR branch, so
# once it appears in done/ on main it is merged. There is no parent session; the Issues themselves carry the order
_aiagent_deps_unmet() {
  emulate -L zsh
  local f="$1" line id
  line=$(head -n 15 "$f" 2>/dev/null | awk '/^depends:/ { sub(/^depends:[ \t]*/, ""); print; exit }')
  for id in ${=line//,/ }; do
    local -a hit=("${f:h}"/done/${id}_*.md(N))
    (( ${#hit} )) || print -r -- "$id"
  done
}

# Number of status: <draft|open> in the current repo
_aiagent_count_status() {
  emulate -L zsh
  local want="$1"
  local base
  base=$(git rev-parse --show-toplevel 2>/dev/null) || { echo 0; return }

  local n=0 f d
  for d in ${(f)"$(_aiagent_get_issues_dirs "$base")"}; do
    for f in "$d"/*.md(N); do
      _aiagent_is_template "$f" && continue
      [[ "$(_aiagent_issue_status "$f")" == "$want" ]] && (( n++ ))
    done
  done
  echo "$n"
}

# Print worktrees that have a claude/* branch checked out, as "path TAB branch"
_aiagent_worktrees() {
  emulate -L zsh
  git worktree list --porcelain 2>/dev/null \
    | awk '$1 == "worktree" { p = $2 } $1 == "branch" && $2 ~ /^refs\/heads\/claude\// { sub(/^refs\/heads\//, "", $2); print p "\t" $2 }'
}

# Path of the worktree that has the branch checked out. Empty if none
_aiagent_branch_wt() {
  git worktree list --porcelain 2>/dev/null \
    | awk -v r="refs/heads/$1" '$1 == "worktree" { p = $2 } $1 == "branch" && $2 == r { print p }'
}

# Build the Builder's branch name from the Issue file. Fails without an id
_aiagent_issue_branch() {
  emulate -L zsh
  local id slug
  id=$(grep -m1 '^id:' "$1" | awk '{print $2}')
  [[ -n "$id" ]] || return 1
  slug=$(grep -m1 '^branch-slug:' "$1" | awk '{print $2}' | tr -d '\r\n[:space:]')
  print -r -- "claude/${id}${slug:+-${slug}}"
}

# Where the current repo stands. Called after merged branches are deleted, so remaining claude/* are waiting on a PR or in progress
_aiagent_status() {
  emulate -L zsh
  local base
  base=$(git rev-parse --show-toplevel 2>/dev/null) || return 1

  print "${base:t}"
  printf '  %-9s%s\n' draft "$(_aiagent_count_status draft)" open "$(_aiagent_count_status open)"

  local -a waits
  local d f unmet
  for d in ${(f)"$(_aiagent_get_issues_dirs "$base")"}; do
    for f in "$d"/*.md(N); do
      [[ "$(_aiagent_issue_status "$f")" == open ]] || continue
      unmet=$(_aiagent_deps_unmet "$f")
      [[ -n "$unmet" ]] && waits+=("${f:t}  (after ${(j:, :)${(f)unmet}})")
    done
  done
  printf '  %-9s%s\n' waiting "${#waits}"
  local w
  for w in "${waits[@]}"; do
    print "           ${w}"
  done

  local -a wts=(${(f)"$(_aiagent_worktrees)"})
  printf '  %-9s%s\n' worktree "${#wts}"
  for w in "${wts[@]}"; do
    print "           ${w#*$'\t'}  (${w%%$'\t'*})"
  done

  local -a branches=(${(f)"$(git for-each-ref --format='%(refname:short)' 'refs/heads/claude/*')"})
  printf '  %-9s%s\n' branch "${#branches}"
  local b
  for b in "${branches[@]}"; do
    print "           ${b}  ($(git rev-list --count "main..$b") commits)"
  done
}

# Delete leftovers under .claude/worktrees/ that git does not track. Registered worktrees made by hand live there too, so registered ones are kept
_aiagent_sweep_wt() {
  emulate -L zsh
  local git_root wt_base
  git_root=$(git rev-parse --show-toplevel 2>/dev/null) || return 0
  wt_base="${git_root}/.claude/worktrees"
  [[ -d "$wt_base" ]] || return 0
  local -a registered=(${(f)"$(git worktree list --porcelain | awk '$1=="worktree"{print $2}')"})
  local d
  for d in "$wt_base"/*(N/); do
    if (( ! ${registered[(Ie)$d]} )); then
      rm -rf "$d"
      echo "Removed stale worktree dir: $d"
    fi
  done
  rmdir "$wt_base" 2>/dev/null || true
}

# Decide whether a worktree may be removed. Not removed while uncommitted changes remain
_aiagent_wt_clean() {
  emulate -L zsh
  local wt="$1"

  local dirty
  dirty=$(git -C "$wt" status --porcelain 2>/dev/null)
  if [[ -n "$dirty" ]]; then
    echo "Uncommitted changes in ${wt}:"
    echo "$dirty"
    echo "Commit or discard them, then run i again."
    return 1
  fi
}

# Discard the Builder's branch, removing its worktree too if it remains. It is destructive, so the default is No
_aiagent_abort() {
  emulate -L zsh
  local branch="$1" wt
  wt=$(_aiagent_branch_wt "$branch")
  _confirm "Abort and delete ${branch}${wt:+ (${wt})}?" || return 0
  [[ -n "$wt" ]] && git worktree remove --force "$wt"
  git branch -D "$branch"
  _aiagent_sweep_wt
  echo "Aborted: $branch"
}

# Remove the worktree of a Builder that has opened its PR. The user merges later, so keep the branch;
# _aiagent_reap deletes it after the merge. The worktree of a session stopped midway is kept
_aiagent_retire_wt() {
  emulate -L zsh
  local wt="$1" branch="$2"

  local state head
  IFS=$'\t' read -r state head < <(gh pr view "$branch" --json state,headRefOid \
    --jq '[.state, .headRefOid] | @tsv' 2>/dev/null)
  [[ "$state" == OPEN || "$state" == MERGED ]] || return 0
  # Do not compare with origin's tracking branch. In repos that delete the remote branch on merge,
  # the ref disappears after fetch --prune and it could not be removed even when merged
  [[ -n "$head" && "$(git rev-parse "$branch")" == "$head" ]] || {
    echo "Kept ${wt}: ${branch} has commits not in the PR."
    return 0
  }
  _aiagent_wt_clean "$wt" || { echo "Kept ${wt}."; return 0 }
  git worktree remove --force "$wt" && echo "Removed worktree: ${wt}"
}

# A pull after a squash merge collides with untracked issue files left on main
# (the version opened and closed on the branch comes back with the merge), so delete them before pulling.
# ids can be assigned per issues/ directory, so match by whether the branch has the same path, not by id
_aiagent_purge_untracked() {
  emulate -L zsh
  local base="$1" branch="$2"
  local f d rel
  for d in ${(f)"$(_aiagent_get_issues_dirs "$base")"}; do
    for f in "$d"/*.md(N); do
      [[ "$(git -C "$base" status --porcelain -- "$f")" == '??'* ]] || continue
      rel="${f#${base}/}"
      git -C "$base" cat-file -e "${branch}:${rel}" 2>/dev/null \
        || git -C "$base" cat-file -e "${branch}:${rel:h}/done/${rel:t}" 2>/dev/null \
        || continue
      rm -f "$f"
    done
  done
}

# Delete merged claude/* branches and worktrees of the current repo. The Builder opens the PR and the user
# merges it on GitHub, so this picks it up the next time i() is opened, or in reap-merged-branches.sh at SessionStart.
# A squash merge does not leave the branch commits in main's history, so --merged cannot find them;
# decide by PR state. The number deleted is returned in REPLY
_aiagent_reap() {
  emulate -L zsh
  REPLY=0

  local base
  base=$(git rev-parse --show-toplevel 2>/dev/null) || return 0
  [[ "$(git branch --show-current)" == "main" ]] || return 0

  local -a branches
  branches=(${(f)"$(git for-each-ref --format='%(refname:short)' 'refs/heads/claude/*')"})

  local b state wt n=0
  for b in "${branches[@]}"; do
    state=$(gh pr view "$b" --json state --jq '.state' 2>/dev/null)
    [[ "$state" == MERGED ]] || continue
    wt=$(_aiagent_branch_wt "$b")
    if [[ -n "$wt" ]]; then
      if ! _aiagent_wt_clean "$wt"; then
        echo "Warning: kept ${b} (${wt})."
        continue
      fi
      git worktree remove --force "$wt"
    fi
    _aiagent_purge_untracked "$base" "$b"
    git branch -D "$b" >/dev/null
    git push origin --delete "$b" 2>/dev/null || true
    echo "Cleaned: $b"
    (( n++ ))
  done

  git worktree prune
  _aiagent_sweep_wt
  REPLY=$n
}

# Repos that i() spans. If an element is itself a git repo, that repo; otherwise the git repos
# directly under it (directories without .git are skipped). If unset,
# only $HOME/dotfiles-public
_aiagent_repos() {
  emulate -L zsh
  local roots_str="${AIAGENT_REPO_ROOTS:-$HOME/dotfiles-public}"
  local -a roots=(${(z)roots_str})
  local r d
  for r in "${roots[@]}"; do
    if [[ -e "$r/.git" ]]; then
      print -r -- "$r"
    else
      for d in "$r"/*(N/); do
        [[ -e "$d/.git" ]] && print -r -- "$d"
      done
    fi
  done
}

# Delete merged claude/* branches and worktrees in all repos. Repos without such branches are skipped without calling gh
_aiagent_reap_all() {
  emulate -L zsh
  local repo
  for repo in ${(f)"$(_aiagent_repos)"}; do
    [[ -n "$(git -C "$repo" for-each-ref --format=x 'refs/heads/claude/*')" ]] || continue
    ( cd "$repo" && _aiagent_reap && (( REPLY )) && _aiagent_pull_main ) 2>&1 \
      | sed "s|^|${repo:t}: |"
  done
}

# Print i() candidates as "action TAB repo TAB target TAB label". The target is an Issue file, PR number or worktree.
# Order is open (implement) → draft (approve) → PR (merge) → worktree (abort). A mistaken abort still stops at the confirmation
_aiagent_entries() {
  emulate -L zsh
  local -a runs drafts merges aborts
  local repo d f b pr busy
  for repo in ${(f)"$(_aiagent_repos)"}; do
    # A repo with a Builder running offers no next run until a merge or abort frees it
    busy=$(git -C "$repo" for-each-ref --count=1 --format=x 'refs/heads/claude/*')
    for d in ${(f)"$(_aiagent_get_issues_dirs "$repo")"}; do
      for f in "$d"/*.md(N); do
        _aiagent_is_template "$f" && continue
        case "$(_aiagent_issue_status "$f")" in
          open)
            [[ -n "$busy" ]] && continue
            # Not offered until the prerequisite Issues are merged. Waiting ones show up in status
            [[ -n "$(_aiagent_deps_unmet "$f")" ]] && continue
            runs+=("run"$'\t'"$repo"$'\t'"$f"$'\t'"$(printf 'run      %-20s %s' "${repo:t}" "${f:t}")") ;;
          draft) drafts+=("approve"$'\t'"$repo"$'\t'"$f"$'\t'"$(printf 'approve  %-20s %s' "${repo:t}" "${f:t}")") ;;
        esac
      done
    done
    # Look for PRs only in repos that still have claude/* branches. Keep it to one gh call per repo
    if [[ -n "$busy" ]]; then
      for pr in ${(f)"$(cd "$repo" && gh pr list --state open --json number,title,headRefName \
        --jq '.[] | select(.headRefName | startswith("claude/")) | "\(.number)\t#\(.number) \(.title)"' 2>/dev/null)"}; do
        merges+=("merge"$'\t'"$repo"$'\t'"${pr%%$'\t'*}"$'\t'"$(printf 'merge    %-20s %s' "${repo:t}" "${pr#*$'\t'}")")
      done
    fi
    # List branches without a worktree too. A branch whose PR was closed without merging can only be picked up here
    for b in ${(f)"$(git -C "$repo" for-each-ref --format='%(refname:short)' 'refs/heads/claude/*')"}; do
      aborts+=("abort"$'\t'"$repo"$'\t'"$b"$'\t'"$(printf 'abort    %-20s %s' "${repo:t}" "$b")")
    done
  done
  (( ${#runs} + ${#drafts} + ${#merges} + ${#aborts} )) || return 0
  print -rl -- "${runs[@]}" "${drafts[@]}" "${merges[@]}" "${aborts[@]}"
}

# Show where things stand only for repos with something pending
_aiagent_status_all() {
  emulate -L zsh
  local repo
  for repo in ${(f)"$(_aiagent_repos)"}; do
    (
      cd "$repo" || exit
      (( $(_aiagent_count_status draft) + $(_aiagent_count_status open) )) \
        || [[ -n "$(git for-each-ref --format=x 'refs/heads/claude/*')" ]] \
        || exit
      _aiagent_status
    )
  done
}

_aiagent_builder_prompt() {
  local issues_dirs="$1"
  print -r -- "You are the Builder. Follow pr-workflow: implement and commit, stop in this session only where pr-workflow asks the user to check or decide something, and fix what they point out with additional commits. Close this Issue and open the PR only after the user approves, or without stopping when pr-workflow step 9 leaves nothing for the user to decide. Push only your own branch; never push to main, and never merge unless the user asks. Do NOT change the status of any other issue file. If you find work outside this Issue's scope, ask the user with AskUserQuestion whether to (a) file it as a new Issue, (b) fix it within this Issue, or (c) skip it. For (a), write it as status: draft following the local-issue skill's format into the main checkout's issues directory (${issues_dirs}), never into this worktree, then return to the original task. Do not stage or commit the draft."
}

# If merely left on a merged working branch (day/* etc.), switch back to main. Issues on the main side are
# untracked, so they carry over. If unmerged or tracked files have changes, stop without switching
_aiagent_back_to_main() {
  emulate -L zsh
  local cur="$1" state
  state=$(gh pr view "$cur" --json state --jq '.state' 2>/dev/null)
  if [[ "$state" != MERGED ]] \
    && ! { git fetch -q origin main 2>/dev/null && git merge-base --is-ancestor "$cur" origin/main; }; then
    echo "Not on main: ${cur} is not merged yet. Switch to main first."
    return 1
  fi
  if [[ -n "$(git status --porcelain --untracked-files=no)" ]]; then
    echo "Not on main: ${cur} has uncommitted changes. Commit or stash them, then switch to main."
    return 1
  fi
  git switch -q main || return 1
  echo "Switched to main from merged ${cur}."
}

# Launch the Issue's Builder in the foreground in its worktree. After it closes, remove the worktree if the PR has been opened
_aiagent_builder() {
  emulate -L zsh
  local git_root="$1" wt_dir="$2" branch_name="$3" rel="$4"

  local -a issues_dirs=(${(f)"$(_aiagent_get_issues_dirs "$git_root")"})
  local -a claude_args=(--model claude-sonnet-5-5 --effort high --permission-mode auto)
  # Out-of-scope drafts go into issues/ on the main side (untracked on main is assumed). It is outside the worktree, so add permission
  local d
  for d in "${issues_dirs[@]}"; do
    claude_args+=(--add-dir "$d")
  done

  (
    cd "$wt_dir" || exit 1
    claude "${claude_args[@]}" --system-prompt "$(_aiagent_builder_prompt "${(j:, :)issues_dirs}")" \
      "/pr-workflow '${wt_dir}/${rel}'"
  )
  cd "$git_root" || return 1
  _aiagent_retire_wt "$wt_dir" "$branch_name"
}

# Cut a worktree for the given Issue file (open) and launch the Builder.
# Only one Builder runs per repo. Order split Issues with depends:, and start the next after the previous PR is merged
_aiagent_run() {
  emulate -L zsh
  local f="$1"
  [[ -n "$f" ]] || return 0

  local git_root
  git_root=$(git rev-parse --show-toplevel) || return 1
  local cur
  cur=$(git branch --show-current)
  [[ "$cur" == "main" ]] || _aiagent_back_to_main "$cur" || return 1

  # Unless cut from a main advanced on another machine, the PR will conflict
  _aiagent_pull_main || return 1

  # i deletes merged branches first, so remaining claude/* are Builders in progress or waiting on a PR
  local -a running=(${(f)"$(git for-each-ref --format='%(refname:short)' 'refs/heads/claude/*')"})
  if (( ${#running} )); then
    echo "Already running in ${git_root:t}. Merge or abort it first:"
    print -rl -- "  ${^running[@]}"
    return 1
  fi

  local branch_leaf unmet
  if ! branch_leaf=$(_aiagent_issue_branch "$f"); then
    echo "Issue is missing an id: $f"
    return 1
  fi
  branch_leaf="${branch_leaf#claude/}"

  unmet=$(_aiagent_deps_unmet "$f")
  if [[ -n "$unmet" ]]; then
    echo "${f:t} depends on unmerged issue(s): ${(j:, :)${(f)unmet}}"
    return 1
  fi

  local branch_name="claude/${branch_leaf}"
  local wt_dir="${git_root}/.claude/worktrees/${branch_leaf}"
  if [[ -e "$wt_dir" ]]; then
    echo "Worktree ${wt_dir} already exists. Remove it first."
    return 1
  fi

  # No launch confirmation. Choosing it in i's fzf counts as the expression of intent

  local rel="${f#${git_root}/}"

  # Run isolated in a worktree. It does not mix with work editing the main checkout directly
  git worktree add "$wt_dir" -b "$branch_name" || return 1

  # Copy the issue file (still untracked on the main side) to the branch and commit it as open only on the branch
  mkdir -p "$(dirname "${wt_dir}/${rel}")"
  cp "$f" "${wt_dir}/${rel}"
  git -C "$wt_dir" add "$rel"
  git -C "$wt_dir" commit -q -m "chore(issues): open ${f:t}"

  # Add directory trust settings for the worktree etc. to bypass Claude Code's safety confirmation prompt.
  # If CLAUDE_CONFIG_DIR is set, what gets read is .claude.json in the config dir, not ~/.claude.json.
  # mv-ing an empty jq output would wipe the settings, so replace only when it has content
  local trust_json="${CLAUDE_CONFIG_DIR:-$HOME}/.claude.json"
  if [[ -f "$trust_json" ]]; then
    local tmp_json
    tmp_json=$(mktemp)
    if jq --arg r "$git_root" --arg w "$wt_dir" \
      '.projects[$r].hasTrustDialogAccepted = true | .projects[$w].hasTrustDialogAccepted = true' \
      "$trust_json" > "$tmp_json" && [[ -s "$tmp_json" ]]; then
      mv "$tmp_json" "$trust_json"
    else
      rm -f "$tmp_json"
    fi
  fi

  _aiagent_builder "$git_root" "$wt_dir" "$branch_name" "$rel"
}

# Squash-merge the PR the Builder opened, then delete the branch and update main.
# The Builder is not allowed to merge (stopped by the system prompt and pr-workflow). A human pressing it here is part of the flow
_aiagent_merge() {
  emulate -L zsh
  local pr="$1"
  _confirm "Merge #${pr} ($(gh pr view "$pr" --json title --jq .title))?" || return 0
  if ! gh pr merge "$pr" --squash; then
    # With required checks pending, an immediate merge is refused. Switch to auto-merge and wait for the checks.
    # If they fail, turn auto-merge off. Left on, the PR would merge without confirmation as soon as a fix is pushed
    echo "Immediate merge blocked (likely required checks). Switching to auto-merge."
    gh pr merge "$pr" --squash --auto || return 1
    if ! gh pr checks "$pr" --watch --fail-fast; then
      gh pr merge "$pr" --disable-auto
      echo "Required checks failed for PR #${pr}. Auto-merge disabled; merge aborted."
      return 1
    fi
    # auto-merge runs asynchronously on GitHub, so wait until it is MERGED (up to 3 minutes)
    local waited=0 state=""
    while (( waited < 180 )); do
      state=$(gh pr view "$pr" --json state --jq .state 2>/dev/null)
      [[ "$state" == "MERGED" ]] && break
      sleep 5
      (( waited += 5 ))
    done
    if [[ "$state" != "MERGED" ]]; then
      echo "Timed out waiting for PR #${pr} to merge after checks passed. Check manually."
      return 1
    fi
  fi
  _aiagent_reap
  _aiagent_pull_main
}

# Pick Issues and PRs across the repos in AIAGENT_REPO_ROOTS and implement, approve, merge or abort them
# (the entry point of the Issue-driven flow)
i() {
  emulate -L zsh
  # Called inside a removed worktree, the fzf preview fails at getcwd
  [[ -d "$PWD" ]] || cd ~

  _aiagent_reap_all

  local -a items=(${(f)"$(_aiagent_entries)"})
  if (( ! ${#items} )); then
    _aiagent_status_all
    return 0
  fi
  items+=("status"$'\t'$'\t'$'\t'"status   show where everything is")

  local sel
  sel=$(print -rl -- "${items[@]}" \
    | fzf --prompt="issue> " --delimiter=$'\t' --with-nth=4 \
          --header="C-o: open in editor" \
          --bind="ctrl-o:execute([ -f {3} ] && ${EDITOR:-nvim} {3})" \
          --preview-window=wrap \
          --preview='if [ {1} = merge ]; then cd {2} && gh pr view {3} && echo && gh pr diff {3} --name-only; elif [ -f {3} ]; then bat --style=plain --color=always --theme=ansi -l md {3}; fi')
  [[ -n "$sel" ]] || { print "i: cancelled" >&2; return 1 }

  local action repo target
  action=${sel%%$'\t'*}
  repo=$(print -r -- "$sel" | cut -f2)
  target=$(print -r -- "$sel" | cut -f3)

  [[ -n "$repo" ]] && { cd "$repo" || return 1 }
  case "$action" in
    run) _aiagent_run "$target" ;;
    approve)
      # Have the full text read before approval. It may be fixed where it opens and then closed

      ${EDITOR:-nvim} "$target"
      _confirm "Approve ${target:t}?" || return 0
      _sed_i "s/^status: draft$/status: open/" "$target"
      print "Opened: ${target:t}"
      _confirm "continue to implement?" && _aiagent_run "$target"
      ;;
    merge)  _aiagent_merge "$target" ;;
    abort)  _aiagent_abort "$target" ;;
    status) _aiagent_status_all ;;
  esac
}
