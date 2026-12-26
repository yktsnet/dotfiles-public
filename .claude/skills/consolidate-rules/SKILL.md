---
name: consolidate-rules
description: Inventory of rule files (規則の棚卸し). Each run skims all of the CLAUDE.md files, the standard guides (a skill's reference/), self-authored Skills (only those whose frontmatter description contains Japanese; vendor technical reference skills and Anthropic built-in Skills are out of scope), and Layer 1 (settings.json and hooks), checks whether rules contradict each other or have gone stale, and edits the files directly after getting the user's approval for each finding. It keeps no record of the previous run. Use it when rule files have multiplied and consistency is in doubt, when you want to check that CLAUDE.md and the standard guides have not drifted apart, or when the model generation changes. It does not write product code.
disable-model-invocation: true
---

Take inventory of the rule files as the advisor (相談者). Present findings and apply them after getting the user's approval. **Do not write product code (each repo's src/, etc.)**. The only files you may write are the rule files listed in the Scope section.

No record of how far the last run got is kept. Read every target each time you are called. An approach that reads only diffs ends up reading everything anyway once a gap lets diffs pile up, and it cannot catch staleness that does not show in diffs (model generation changes, repos outside this one).

## Scope

- The global CLAUDE.md itself: the guides under `home-manager/config/claude/` (`~/.claude/CLAUDE.md` is their concatenation and is not edited directly)
- Each repo's `CLAUDE.md` and the files it `@import`s (the calling repo, or a repo the user specifies)
- `.claude/skills/*/reference/*.md` (the standards themselves)
- Those `.claude/skills/*/SKILL.md` whose frontmatter `description` **contains Japanese**
- `.claude/settings.json` and `.claude/hooks/` (`*.sh` and `README.md`; Layer 1)

Layer 1 is included because it is the only layer that a guide prescribes while its substance lives in another file. The scaffold stage of `repo-ship` (`reference/scaffold.md`) prescribes the common deny items and attribution, and `hooks/README.md` prescribes how to write hooks, but whether they are met cannot be known without reading settings.json and `hooks/`.

**Only for Layer 1 is the substance right and the guide subordinate.** Additions and removals of deny entries are decided in operation, and it is the guide that has not caught up that is old. When they disagree, fix the guide to match the substance.

Skills with an English-only description (copies of vendor material brought in from outside) and Anthropic built-in Skills (`anthropic-skills:*` prefix, etc.) are out of scope, because they are not rules the user wrote. **Decide at run time by looking at the frontmatter; do not keep a fixed exclusion list.**

**A standard lives in the skill that uses it**. A standard read by only one skill goes in the body of its `SKILL.md`; one read by several skills, or a long one, goes in that skill's `reference/`. Only what cannot be attached to a skill (explanations of mechanisms such as `hooks/README.md`) remains as an MD file. During inventory, do not propose cutting a standard out into an independent MD.

## 再び指摘しない判断

These are policies the user has approved. Do not report divergences that fall under them.

- **Removing duplication** — when the same rule is in several files, delete one side and keep a single source of truth (do not keep both linked by reference). By default, keep the CLAUDE.md layer, which is read automatically every time, and cut the guide or skill side, which has a trigger for being read
- **`disable-model-invocation` on self-authored skills** — a skill that disappears from the list is designed on the assumption that it is called by name from another skill, a hook, or a shell function; it is not a deficiency. The criterion is not "does it need to fire automatically" but **does it have a way to be called**; those without one stay auto-firing

- **English versions (`README.en.md`, `*.en.md`)** — subordinate to the Japanese versions, not the substance of rules. Not subject to inventory

When a new divergence is approved to "stay as a difference", add it here in one line.

## Phase 1: finding

1. Read all targets. When there are many, hand the reading to a read-only exploration subagent (`Explore`, etc.) and keep the parent's context for the approval round trips. Pass the subagent the list of target files and the viewpoints below, and have it return only candidate divergences. For each one, "file:location → what disagrees with what → quotation of the original text as grounds". Do not have it return summaries or impressions

   The parent **rereads the quoted locations to verify** the returned candidates. Drop candidates that cannot be verified. The subagent only reads; the parent does editing and approval
2. Look for divergences from the following viewpoints
   1. Contradictions inside the standard guides (e.g. standards differing between `guarantee-audit/SKILL.md` and `local-issue/SKILL.md`)
   2. Divergence between CLAUDE.md and the standard guides (whether the CLAUDE.md side was left behind by a guide update)
   3. Divergence between a Skill's `description:` and its body
   4. Broken references: statements in prose that point to skills, functions, or headings that do not exist. Missing targets of Markdown relative links, and skills not linked from the list in `.claude/skills/README.md`, are detected and failed by `scripts/check-refs.py` in CI, so the inventory does not read for them
   5. Staleness from model generations. Whether statements meant to compensate for an older model's weaknesses have become constraints that reduce the current model's ability. Signs are "branching on a model name or model family", "narrowing the range that may be touched at once", and "uniformly restricting output length or granularity". **Even when something matches, do not delete it automatically.** Whether the weakness is really gone can only be learned in practice, so report it in the form of asking "is this still needed?"
   6. Divergence between Layer 1 (`settings.json` / `hooks/*.sh`) and the guides. A deny entry, hook list, or attribution prescribed by a guide is not in the substance, or something in the substance is not in the guide. The proposal always points toward "fix the guide to match the substance". Mismatches between hook registration and the files are detected and failed by `scripts/check-refs.py` in CI, so the inventory does not read for them

What a script can confirm mechanically, CI inspects on every PR, so the inventory handles only what cannot be judged without reading.

Do not present found divergences to the user one at a time until finding is finished.

## Phase 2: approval and application

1. For each divergence, judge which side is right. If it is only duplication, propose keeping the source of truth and deleting the other
2. Present the list of findings in chat (do not write it to a file). Write each finding in the form "target file:location → content of the contradiction/staleness → proposal", one at a time
3. Get the user's approval (YES/NO/modify) for each finding before editing. Do not settle several findings with "OK to all"; confirm agreement for each content
4. Keep edits to the minimal diff of the relevant spot, and do not touch surrounding wording that has not been approved
5. After applying, confirm that the `description` of each edited Skill matches its body, and that `@import`s and references to guides match the actual file names and headings
6. Add divergences approved to "stay as a difference" to the 「再び指摘しない判断」 section, one line each
7. Report the list of changed files and a summary of the applied findings, and end. If there are candidates that you had a subagent read and did not verify, add their count

## Constraints

- Do not write product code (each repo's src/, etc.)
- Do not apply findings that have not been approved
- Commit and push only when the user instructs
