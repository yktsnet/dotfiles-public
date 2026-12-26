---
name: mvp-docs
description: Create PLAN.md and JUDGE.md as a pair and grow them during implementation. Use when starting a new implementation in dialogue with 「こういうのを考えている」, when planning cleanup or renovation of an existing repo, and right after making a design decision during implementation. Holds the purpose and creation timing of the two documents, the granularity of decisions to record (criteria for not piling up too many), and templates. Elevating them into a README is the readme stage of repo-ship.
disable-model-invocation: true
---

# mvp-docs

Create PLAN.md and JUDGE.md as a pair. Never create only one.

- **PLAN.md** — what has to be achieved to be done. Write it before starting and fix the completion conditions first.
- **JUDGE.md** — why that implementation. During implementation, append one entry at a time, right when a decision is made.

Both are scaffolding and do not persist. Delete them once elevated into the README (`repo-ship/reference/readme.md` §6).

Write both in Japanese, following the templates.

## 0. Premise: I do not invent the contents of JUDGE.md

JUDGE.md is a record of the user's judgments, not an instruction file for the AI. The moment I fill in "why X was chosen", the document loses its meaning, and that fabrication flows straight into the README's Design Decisions and `docs/design-decisions.md`.

My role is to **ask and record**. If the reason for a judgment has not come out in the dialogue, ask the user without filling it in. I may lay out options and present trade-offs. The user chooses.

I may write a draft of PLAN.md. But the completion conditions and scope are settled in dialogue.

## 0.5. Connection with phases (judge before starting)

**This Skill only writes documents and does not decide whether implementation is allowed.** Who implements follows the phase declared in the repo's CLAUDE.md and the role separation of the `local-issue` skill. Read those for the judgment. Do not copy it here.

Do not go straight from the written PLAN into code. Route A (renovation proposal) is not a driving document of the MVP phase, so it may be written regardless of phase.

File hygiene follows `repo-ship/reference/scaffold.md` §3. **Do not make just the frame and leave it.**

## 1. Route judgment

| Route | Starting point |
|---|---|
| **A cleanup / renovation** | You want to work on the foundation of an existing repo |
| **B new implementation** | A dialogue starting from 「こういうのを考えている」 |

**For location, both put `PLAN.md` / `JUDGE.md` directly in the repo root.** They are disposable scaffolding and rot without updates unless they are somewhere in view. Do not put them in `docs/` (that is a refuge for keeping the README to one claim, and remains after publishing. `repo-ship/reference/readme.md` §7).

Combine judgments into one per repo. Split as `PLAN-{topic}.md` only when several renovation plans run in parallel.

## 2. When to create

**PLAN.md**
- Route A: write **after** measuring and reading the current state of the target. Put measured values, not estimates, and mark projections as 「見込み」.
- Route B: right after the direction becomes visible in dialogue, **before** writing code. Fix the completion conditions while not a single line of code is written.

**JUDGE.md**
- **Create it when the first entry appears.** Do not commit an empty frame first (`repo-ship/reference/scaffold.md` §3). If there are options discarded while writing PLAN, that is often the first entry.
- Thereafter, **append right when a decision is made**. Do not write them up together after implementation settles down (written later, granularity drops and the count swells).

## 3. Order of dialogue for Route B

Only this route involves the type (Type A / B / C). Route A is a plan to fix the foundation of an existing repo, so it does not ask the type.

Settle in this order. Items skipped stay in the 「未確定」 section; do not pretend they are filled.

0. **Decide the repo's type (Type A / B / C)** — the decision tree and litmus test are in `repo-ship/reference/readme.md` §1. Do not copy them here. Decide it before the completion conditions, because the shape of DoD changes by type ("could build it", "can use it", or "understood it"). Leave the decided type and why in one line at the top of PLAN.
1. Who uses it for what (1–2 sentences)
2. **Completion conditions (DoD)** — derive backward from a state where the README can meet the minimum of that type (`repo-ship/reference/readme.md` §2). In addition, "a real user can use it for a day" × "a third party understands its value in 30 seconds" (`.claude/skills/module-dev/SKILL.md`). **For Type C, "the results table appears in the README body" must be in DoD** (the conclusion is unknown until measured, so it cannot end without numbers)
3. What not to do — not cutting it here makes it swell later
4. Names and boundaries of concepts — entities, processing stages, divisions of information sources. This is the part moved to `context/domain.md` after publishing, so isolate it in an independent section even within PLAN
5. Sequencing — with dependencies

## 4. Granularity (the core of this document)

### JUDGE.md — conditions for a judgment to record

Write only those meeting **all** of the following.

1. There were two or more real options and one was discarded
2. Changing it later costs something (data format, public surface, added dependency, position of a boundary, contract with outside)
3. Reading the code does not reveal the reason

What not to write:

- Things decided automatically by conventions or existing structure (written in `conventions.md`, the environment is Nix-managed, etc.)
- Things where effectively only one choice existed
- Details decided naturally during implementation (variable names, function splits, how to use a library's API)
- Things that can be changed later at no cost
- Bug-fix history and records of trial and error (the domain of git log)

### Upper limit on count

**The guide is 7±2 entries per repo. Exceeding 10 is a sign granularity has dropped**: before appending, reread existing entries and see whether they can be merged. If they cannot, suspect that the new entry itself may not meet the three conditions.

The limit exists not "to drop important judgments" but **not to bury big judgments under small ones**. A JUDGE.md with 20 entries cannot be elevated into either the README or `docs/design-decisions.md`.

### Length of one entry

3–6 lines. If it does not fit in the template's 4 items (判断 / 選択肢 / 決め手 / 再検討の境界), several judgments are mixed.

An entry for which you cannot write 「再検討の境界」 (what condition changing would make you revisit this judgment) is not a judgment in the first place but a work note. **This one line works best as a granularity filter.**

### PLAN.md — granularity of work units

Cut one line of the action plan by **whether "the measure of completion can be written in one line"**. If it cannot, it is too coarse, so split. Conversely, if the measure of completion only points to one spot in the code, it is too fine, so bundle.

## 5. Templates

- `templates/PLAN-cleanup.md` — Route A. Align each item as 「現状 / 改善策 / 効果」, with an action plan with dependencies at the end
- `templates/PLAN-new.md` — Route B
- `templates/JUDGE.md` — common

Use only **the applicable** sections from the template headings. Delete sections that cannot be filled. Do not commit with placeholders left (`repo-ship/reference/scaffold.md` §3).

## 6. Exit

When handing to implementation: in the Issue-driven phase, hand one line of PLAN's action plan to `local-issue` as one Issue. Otherwise the advisor (相談者) implements directly and returns to JUDGE.md each time a judgment is made.

When it is time to write the README, hand it to the readme stage of `repo-ship`. The three-way sorting of PLAN (discard progress / scope to README / concept definitions to `context/domain.md`) and deletion are its job, not done by this skill.
