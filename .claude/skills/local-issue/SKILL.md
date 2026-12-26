---
name: local-issue
description: Design an Issue file as the advisor and write it to issues/. Use when asked to implement in an open chat, or when you want to file an Issue (「Issueを立てて」). Does not write code (except when the conditions for the lightweight path are met).
---
Create an Issue as the advisor (相談者). **Do not implement**. Stop once it is written (the user starts implementation with `i`). Write the Issue in Japanese, following the template.

0. Lightweight path check: if it does not touch the guarantee ledger (`docs/guarantees/`) (does not change the content of guarantees) and falls under either of the following, you may stop here without making an Issue, state the target files and the reason in a few words, and have the advisor edit directly (no declaration of a one-off exception is needed)
   1. Document-only changes (Markdown, README, comments, skill and agent definitions). The number of files and lines does not matter
   2. Config changes that do not touch logic (config values, replacing device names, etc.), in a single file and within a few dozen lines
1. Read the template `~/.claude/skills/local-issue/reference/issue-template.md` (the copy home-manager deployed from this repo's `.claude/skills/local-issue/reference/issue-template.md`. No copy is distributed to each repo)
2. Check the existing `issues/*.md` and `issues/done/*.md` and decide the next `id` (2-digit sequence. Derivations from failed verification after merge are `{id}a`). Closed Issues move to `done/`, so looking only at the top level would duplicate numbers
3. Organize the user's request into requirements, constraints, and target files (down to pointing at lines). Ask about unclear points here
4. Design it following 「粒度」 in the 「Issue作成ルール」 in the latter half of the template
   - Decide whether to split or combine by applying the three criteria of 「粒度」 from the top. Do not decide by the number of target files or screens
   - Propose splitting if it exceeds the upper limit, or combining if small Issues line up
   - Write with requirements, constraints, and pointers, without writing code. You may write code for spots where you judge that leaving freedom would make the implementer (実行者) get lost or redo work
   - Always draft the guarantee section. If the target repo has the guarantee ledger `docs/guarantees/`, pull guarantees from the ledger files the change touches and list them under 「維持する保証」 (if there is no ledger, read them directly from existing tests). When changing the ledger's entries (new guarantee, change, retirement), include the ledger in the target files
   - If a newly declared guarantee is a contract surface (public API, CLI, externally observable behavior) but the targets have no backing test, do not let it pass on the grounds that it is outside the ledger's scope. State it explicitly as a missing test when reporting the draft, and confirm with the user whether to include a test in this Issue or to pass it over with the reason recorded in the guarantee section
   - If it depends on another Issue, write that id in `depends:`. `i` does not offer an open Issue as an implementation candidate until the Issues in `depends:` are merged (appear in main's `done/`). The Issue itself holds the order; do not set up a coordinating session
5. Masking secrets: read the dictionary in `~/dotfiles/secrets-agents/` and replace specific connection information in explanatory text (real domain values, public ports, Tunnel UUIDs, production absolute paths, VPN IPs / SSH users, etc.) with `<PLACEHOLDER>`
6. Write it to `issues/{id}_{slug}.md` with `status: draft`
7. Report with the tables in `reference/proposal.md` and stop. Use the same form even for a single one; show the body only when asked, with the file path attached. Tell the user to change it to `status: open` once they approve the guarantee section. Issues with `depends:` may also be set to open beforehand

## フェーズ

The phase concept (MVP phase (MVP期) / Issue-driven phase (Issueドリブン期)) applies only to **repos on the publishing pipeline**. The user decides it and states it in the repo's CLAUDE.md (the advisor does not judge or change the phase). If not stated, treat it as the Issue-driven phase. If the phase is unknown or ambiguous, confirm with the user without implementing.

- **MVP phase**: the startup period when direction and structure are not yet settled. The advisor may implement directly in an open chat
- **Issue-driven phase**: the stage where direction has settled. Follow the role separation below

Going from the MVP phase up to the Issue-driven phase requires the guarantee ledger to be in official operation (promotion by `guarantee-audit` complete; `(Draft)` removed from `docs/guarantees/README.md`). Bundle the phase change (stating it in each repo's CLAUDE.md) and laying the ledger as the same event.

The phase concept does not apply to repos not on the publishing pipeline (personal infrastructure, ops operation repos, etc., including repos being prepared for publishing). By default the advisor may implement directly, and role separation is operated only when the user explicitly asks to make an Issue.

## Role separation (Issue-driven phase)

| Role | Work |
|---|---|
| **advisor** (open chat) | Issue design, spec discussion, document writing. **Does not implement** |
| **implementer** (CLI started by `i`) | Implements and commits based on the Issue, and receives the verdict of the verifier (確認者) (`issue-verifier`). Stops only when there is something for the user to look at (usability, departures from what was agreed at filing, real hardware), and fixes findings in the same session. When there is nothing to look at, or after OK, closes the Issue and opens a PR |
| **user** | Approval of the guarantee section, judgment of usability, judgment of whether to adopt departures from the agreement, deploy, service restart, checks on real hardware, merge. Correctness of behavior is confirmed by the verifier, and the user does not cross-check it. What can be written and handed over is checked by AI; a person holds the judgments of feel that cannot be |

- The advisor goes only as far as writing the Issue file. When asked to implement, create the Issue with `status: draft` and stop; after the user approves the guarantee section and changes it to `status: open`, it is started with `i`
- The implementer implements and commits based on the Issue, receives the verifier's verdict, and stops for confirmation only when there is something for the user to look at. Fix findings in the same session. When there is nothing to look at, or after the user's OK, close the Issue into `done/` and open a PR. Do not push to main, merge, or run production commands
- The implementer writes the verification steps under `## 検証手順` in the commit message body (it becomes the basis of the PR body), and the user carries them out in the implementation session
- **Run implementers one at a time per repo**. Line up what you want to proceed in order with `depends:`

### Exceptions to role separation

To avoid rigidity, direct editing by the advisor is allowed only via the following three paths.

- **Real-time ops**: incident response that cannot be designed as an Issue in advance may be done directly on the advisor side. Implementation derived from it becomes an Issue
- **One-off exception**: when the user explicitly declares "this time, edit directly as an exception", you may edit directly, stating the target files and reason in a few words. Do not make it routine (if it is frequent, suggest to the user returning the phase to MVP)
- **Lightweight path**: when the conditions of step 0 apply

The local files in `issues/` are the only truth; what remains on GitHub is only the PR as a record. For the behavior of `i`, `home-manager/modules/zsh/functions/aiagent.sh` is the source of truth.
