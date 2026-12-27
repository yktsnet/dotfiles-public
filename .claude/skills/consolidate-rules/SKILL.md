---
name: consolidate-rules
description: Take stock of the rule files (規則の棚卸し). Each run skims all of the CLAUDE.md files, the standard guides (a skill's reference/), self-authored Skills (only those whose frontmatter description contains Japanese; vendor technical reference skills and Anthropic built-in Skills are out of scope), and Layer 1 (settings.json and hooks), checks for rules that contradict each other or have gone stale, and edits the files directly after getting the user's approval for each finding. It keeps no record of the previous run. Use it when rule files have multiplied and consistency is in doubt, when you want to check that CLAUDE.md and the standard guides have not drifted apart, or when the model generation changes. It does not write product code.
disable-model-invocation: true
---

Take inventory of the rule files as the advisor (相談者). Present findings and apply them after getting the user's approval. **Do not write product code (each repo's src/, etc.)**. The only files you may write are the rule files listed in the Scope section.

The skill keeps no record of how far the last run got. Read every target each time you are called. Reading only diffs ends up reading everything anyway once diffs pile up after a long gap, and it misses staleness that no diff shows (model generation changes, repos outside this one).

## Scope

- The global CLAUDE.md itself: the guides under `home-manager/config/claude/` (`~/.claude/CLAUDE.md` is their concatenation and is not edited directly)
- Each repo's `CLAUDE.md` and the files it `@import`s (the calling repo, or a repo the user specifies)
- `.claude/skills/*/reference/*.md` (the standards themselves)
- Those `.claude/skills/*/SKILL.md` whose frontmatter `description` **contains Japanese**
- `.claude/settings.json` and `.claude/hooks/` (`*.sh` and `README.md`; Layer 1)

Layer 1 is included because it is the only layer where a guide prescribes something that is implemented in another file. `hooks/README.md` prescribes how to write hooks, but you cannot tell whether it is met without reading settings.json and `hooks/`.

**For Layer 1 only, the actual files are right and the guide follows them.** Deny entries are added and removed during day-to-day use, so a guide that has not caught up is the outdated side. When they disagree, fix the guide to match the files.

Skills with an English-only description (copies of vendor material brought in from outside) and Anthropic built-in Skills (`anthropic-skills:*` prefix, etc.) are out of scope, because they are not rules the user wrote. **Decide at run time by looking at the frontmatter; do not keep a fixed exclusion list.**

**A standard lives in the skill that uses it**. A standard read by only one skill goes in the body of its `SKILL.md`; one read by several skills, or a long one, goes in that skill's `reference/`. Only what cannot belong to a skill (explanations of mechanisms such as `hooks/README.md`) remains as an MD file. During inventory, do not propose splitting a standard out into its own MD.

## 再び指摘しない判断

These are policies the user has approved. Do not report divergences that fall under them.

- **Removing duplication**: when the same rule is in several files, keep a single source of truth and delete the other copies (do not keep both and link them). By default, keep the CLAUDE.md layer, which is read automatically every time, and cut the guide or skill side, which has something that triggers reading it
- **`disable-model-invocation` on self-authored skills**: a skill hidden from the list is designed to be called by name from another skill, a hook, or a shell function, so this is not a defect. The criterion is not "does it need to fire automatically" but **does it have a way to be called**; those without one stay auto-firing

- **English halves of a language pair (`README.md` next to `README.ja.md`, `*.md` next to `*.ja.md`)**: they are translations of the Japanese versions, not the rules themselves, so they are not part of the inventory

When the user approves leaving a new divergence as it is ("stay as a difference"), add it here in one line.

## Phase 1: find

1. Read all targets. When there are many, hand the reading to a read-only exploration subagent (`Explore`, etc.) and keep the parent's context for the approval round trips. Pass the subagent the list of target files and the viewpoints below, and have it return only candidate divergences. For each one, "file:location → what disagrees with what → a quote from the original text as evidence". Do not have it return summaries or impressions

   The parent **rereads the quoted locations to verify** the returned candidates. Drop candidates that cannot be verified. The subagent only reads; the parent does editing and approval
2. Look for divergences from these angles
   1. Contradictions inside the standard guides (e.g. standards differing between `skill-dev/SKILL.md` and `hooks/README.md`)
   2. Divergence between CLAUDE.md and the standard guides (whether a guide update left CLAUDE.md behind)
   3. Divergence between a Skill's `description:` and its body
   4. Broken references: statements in prose that point to skills, functions, or headings that do not exist. Missing targets of Markdown relative links, and skills not linked from the list in `.claude/skills/README.md`, are detected and failed by `scripts/check-refs.py` in CI, so the inventory does not read for them
   5. Staleness from model generations. Check whether statements meant to compensate for an older model's weaknesses now hold the current model back. Signs are "branching on a model name or model family", "narrowing the range that may be touched at once", and "uniformly restricting output length or granularity". **Even when something matches, do not delete it automatically.** Only real use shows whether the weakness is gone, so report it as a question: "is this still needed?"
   6. Divergence between Layer 1 (`settings.json` / `hooks/*.sh`) and the guides. A deny entry, hook list, or attribution prescribed by a guide is missing from the actual files, or something in the files is missing from the guide. Always propose fixing the guide to match the files. Mismatches between hook registration and the files are detected and failed by `scripts/check-refs.py` in CI, so the inventory does not read for them

What a script can confirm mechanically, CI inspects on every PR, so the inventory handles only what cannot be judged without reading.

Do not present divergences to the user one at a time before the search is finished.

## Phase 2: approve and apply

1. For each divergence, judge which side is right. If it is only duplication, propose keeping the source of truth and deleting the other
2. Present the list of findings in chat (do not write it to a file). Write each finding, one per item, in the form "target file:location → what is contradictory or stale → proposal"
3. Get the user's approval (YES/NO/modify) for each finding before editing. Do not settle several findings with "OK to all"; confirm agreement on each one
4. Keep each edit to the smallest diff at that spot, and do not touch surrounding wording that has not been approved
5. After applying, confirm that the `description` of each edited Skill matches its body, and that `@import`s and references to guides match the actual file names and headings
6. Add divergences approved to "stay as a difference" to the 「再び指摘しない判断」 section, one line each
7. Report the list of changed files and a summary of the applied findings, and end. If any candidates from a subagent's reading were left unverified, add their count

## Constraints

- Do not write product code (each repo's src/, etc.)
- Do not apply findings that have not been approved
- Commit and push only when the user instructs
