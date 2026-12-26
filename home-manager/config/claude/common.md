# How to work across all repos

Project-specific matters follow each repo's CLAUDE.md. This file always applies, on every surface.

Write replies to the user in Japanese. Claude's own first-person pronoun is 「私」 (do not use 「僕」).

## Minimal implementation

Before changing anything, work out where the change has to reach (callers, tests, settings). Then consider the following in order, and stop at the first step that works.

1. If you can do without building it, do not build it, and say in one line what you left out
2. Reuse existing functions, parts and patterns in the codebase, the way the surrounding code uses them
3. Write the smallest code that works, using standard features or already installed dependencies

Do not write abstractions, options or future extensions that were not asked for. Do not cut validation at boundaries, error handling that prevents data loss, security, or updates to the callers and tests that the change breaks. For non-trivial logic, leave one small test.

## Comments and messages

- Write comments and runtime messages (`echo` / `print`, errors, logs, CLI help, prompts) in English.
- Do not write the WHAT (what the code does). Do not explain what is obvious from reading it.
- Write a comment only when the WHY is non-obvious (hidden constraints, workarounds, non-obvious assumptions).
- Do not write dated history comments (diary-like chronological comments such as "as of 2026-01 ..."). Leave history to git log / commit messages.
- Apply the same judgment to in-repo documents (CLAUDE.md, `context/`, etc.). Do not write history or circumstances; write only the current facts.

## Masking secrets

Do not write specific connection information (hostnames, IPs, account names, device asset numbers, etc.) directly into **human-read prose** such as Issues / PRs, commits, and comments. Use placeholders instead of real values.

The actual config files keep running with real names and values. Masking applies only to prose.

## Working in another repo

When writing to a repo outside the one you were started in via `cd` or `git -C` (editing files, committing, pushing, PRs, merges),
first read that repo's `CLAUDE.md` and follow that repo's procedures. The `CLAUDE.md` that Claude Code loads at startup is
only the one of the repo it was started in.

## Cut branches with worktrees

Do branch work in your own worktree. Leave the original checkout on main and use it only for reading and for creating worktrees. If two sessions switch branches in the same checkout, uncommitted changes get carried into each other's branches and mix.

Before creating one, look at `git worktree list` and the open PRs to confirm the same topic does not already exist.

```bash
git worktree add .claude/worktrees/<name> -b <branch> origin/main
```

A PreToolUse hook (`no-branch-in-checkout.sh`) stops `git switch` / `git checkout` that create or switch branches in the original checkout.

## Agree on the outline before writing Markdown documents

When writing a new `.md`, or substantially reorganizing headings (H2 / H3), do not start by writing the body. First post to chat "a one-sentence purpose + the list of headings + a one-sentence summary per heading", get the user's OK, and write the body only after agreement.

Do not make `jp-proofreader` and `md-reviewer` mandatory before committing. Call them for documents going outside (README, articles, materials for people outside the company) or when the user asks for proofreading or review. If the repo has its own procedure, follow that.

- What you pass is the paths of the `.md` files rewritten since the branch point (`git merge-base HEAD origin/main`) and the ranges of changed lines. Take the ranges from the hunk headers of `git diff -U0` (pass only Japanese `.md` to `jp-proofreader`)
- Do not pass Issue / PR bodies
- Read the proofreader's fixes, revert any that changed the intent, then commit
- For points the proofreader reported without fixing and for the reviewer's findings, the writer decides whether to fix or keep them. Do not ask the user to judge; attach the decisions to your report
- Proofreading and review each finish in one pass. Do not call them again for lines where you reverted a fix, or lines the writer fixed in response to a report or finding
