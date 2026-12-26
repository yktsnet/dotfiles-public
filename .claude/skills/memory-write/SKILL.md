---
name: memory-write
description: Procedure for when a write to persistent memory (永続メモリ, ~/memory/) is stopped by gate-memory-write.sh. Decides where to write, whether it is needed, how to propose it to the user, and the format. Also used for updating, deleting, and compressing existing memories.
disable-model-invocation: true
---

# memory-write

`gate-memory-write.sh` stopped a write to `~/memory/` with `ask`. By the time you are here, you have already
decided "to write" and hold a draft. **Undo that decision once.**

Go through these in order. If it fails even one, either do without writing it or take it somewhere else.

---

## 1. Is this really where it belongs?

An existing place is almost always right. **Memory is the last resort.**

| What you are about to write | Where it really belongs |
|---|---|
| A procedure or norm whose condition you can state as "when doing ..." | The relevant skill. If there is none, create one with `skill-dev` |
| A common standard or guide | The `SKILL.md` or `reference/` of the skill that uses it |
| Tool installation or environment knowledge | Right above the `.nix` that wires the tool, or where its config lives (`home-manager/config/<app>/README.md`). Ways to install things outside nixpkgs are in the `reference/` of the `nix-tool-install` skill |
| That repo's structure, conventions, operation | That repo's `CLAUDE.md` / `context/` |
| Non-obvious assumptions, constraints, pitfalls of code | **A comment right above that code** |
| Records of experiments and verification | That repo's ledger (`note/`, etc.) |
| Real values and connection information | `secrets-agents/` (sops-managed. The Agent cannot write it, so hand it to the user) |
| Material for people to read (article plans, reading notes, etc.) | A place for humans that AI is not made to read |

Judge by "**which file does the person who needs this knowledge have open?**" Write it in that file.

Actual examples (things previously evicted from memory):

- "Directly editing main while in a worktree is legitimate" → right above the function that works on that premise (`zsh/functions/aiagent.sh`)
- "A specific version of a tool does not start in the recording environment" → the skill that uses that tool
- "It is normal for the working tree to look dirty on a certain machine" → that repo's `CLAUDE.md`
- "Internal link format of the article site" → the skill that writes those articles

If adding a phrase to an existing place is enough, that is the answer. **Holding it twice always lets one side rot.**

## 2. Two tests

It was none of the above. Memory is right only when **both** of the following are met.

**(a) It exists only there** — it cannot be derived from code, git history, docs, or skills.
Why it was decided that way / what was tried and rejected / how it turned out when measured, fall here.

**(b) It changes the next action** — knowing it changes your judgments and proposals.

**How to tell:** say in one sentence "if I work without reading this, what specifically will I get wrong?" If you cannot say it, do not write it.

- ○ "I would put the age key inside the restic repo and, without noticing the cycle, make restoration impossible"
- ○ "I would paste an HTTPS clone URL and push a work repo with a personal account"
- ✗ "Without knowing the battery was at 76%..." → nothing happens. Do not write it

Typical failures:

| What you tried to write | Why it fails |
|---|---|
| Record of work whose implementation is complete | git log has it |
| The repo's current structure | Reading it shows it |
| Version numbers, release status | Rots quickly |
| "Remaining tasks", "plan to ..." | Issues hold them |
| Device specs and health values | Knowing them does not change judgment |
| History of completed migrations and retirements | Write only the current state in docs and discard the history |

## 3. Propose to the user

Present only what has passed this far. **Do not write silently.** Include the following in the proposal.

```
memory に残すことを提案します。

宛先: ~/memory/<slug>.md（新規 / 既存の <name> を更新）
理由: <(b) の1文 — これを読まずに作業すると何を間違えるか>
他の置き場を採らなかった理由: <1 の表のどれに近く、なぜ違うか>

<本文のドラフト全文>
```

Even when the user explicitly asks you to "remember this", show the destination and draft. **Do not write until approved.**

## 4. Format

One fact per file at `~/memory/<slug>.md`. **Create neither subdirectories nor index files** (`ls ~/memory/` is the index).

```markdown
---
name: <kebab-case; must match the file name>
description: <one line: not what is written in it, but what it lets you say>
---

<start with the conclusion; convert relative dates ("last week") to absolute dates>

**Why:** <why it was judged so; this is the core>

**How to apply:** <what I will change next>
```

- Link related memories with `[[name]]`. **Do not link to a name that does not exist** (there is no index, so nobody fixes broken links)
- Do not arrange history chronologically. Write only the reason it is so now
- Do not mix progress, versions, or completion reports into the body (if one item rots, trust in all of it drops)
- Japanese writing style follows `jp-writing`

## 5. Update, delete, compress

- Before writing, look at `ls ~/memory/`. If the same subject exists, **rewrite that one instead of creating a new one**
- A memory whose premise has changed is **rewritten**, not appended to. Do not leave "it used to be like this"
- Once the source of truth exists elsewhere (skill / docs / code), move the content there and **delete** it
- Deletion is also stopped by the gate. Delete after getting the user's approval

`ls` works as an index up to a dozen or so entries. Beyond that, propose not adding categories but **applying the two tests of section 2 to all entries again to reduce them**.
