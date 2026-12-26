---
name: guarantee-audit
description: Audit of the guarantee ledger (保証台帳). Extracts public-surface guarantees from existing tests, writes out a draft of the guarantee ledger docs/guarantees/ for the user's approval, adds the approved missing tests on the spot, and promotes the ledger to official operation. Use when first laying a ledger in a repo that has tests, or when you suspect the ledger and tests have diverged.
disable-model-invocation: true
---

This is outside the stage order of `repo-ship`. Insert it before the readme stage only for shared repos (「Shared repos」 in `repo-ship`) that have tests (because the README links to the ledger).

Take inventory of the guarantee ledger as the advisor (相談者). You are responsible for drafting the ledger, adding approved missing tests, and promoting the ledger to official operation. Missing tests are not turned into Issues (at the point of approval the assertion is fixed and no freedom in implementation remains; an Issue is control over freedom, and there is no freedom to control). **Do not write product code (src/)**.

1. Check the premise: confirm that the target repo has no `docs/guarantees/`
   - If it already exists, the repo has been inventoried. In that case, read steps 2–3 as "check the diff between the current ledger and the tests" (divergence check mode). Also fix places that depart from the structure in step 3 (the same target scattered across several files, several promises in one row, things that should not be listed being listed)
   - If there is a single-file `docs/guarantees.md`, that is the old form. In divergence check mode, rebuild it into `docs/guarantees/` in the form of step 3
   - If there is not a single test, report that you should start from the first test with an ordinary Issue rather than a ledger. In an **inventory context** (run retroactively on an existing repo), stop here. In a **pipeline context** (inserted before the readme stage of `repo-ship`), do not stop; report explicitly that it was skipped and proceed to the readme stage
2. Extract: read every test file in the repo and write out the behaviors the tests pin down as natural-language guarantees
   - Sort into the contract surface (public API, CLI, distributables, externally observable behavior) and internal implementation, and list **only the contract surface**
   - Attach the source (test file and test name) to each guarantee
   - Ask the user at this point only about surfaces where it is hard to decide between contract surface and internal implementation (CLI internal functions, etc.)
3. Write the draft: write the extraction result to `docs/guarantees/` as a draft. **Do not paste the whole list into chat** (what the user reviews is the file). Follow the example in `reference/example-guarantees.md` for structure and format (that example is the source of truth for the skeleton). Key points:
   - **Put rules that a person can read and understand in the entry point `docs/guarantees/README.md`**. Unless whoever opens the ledger can read its purpose and how to add to it, even after the person who laid it is gone, it turns into a form that grows a section per Issue. The README has the following six things, each within a few lines
     - Purpose: three things — read in one place what is currently promised, pull the 「維持する保証」 for the next change, and keep promises that have no test. Also write that **behavior not listed here is not a promise and may change without notice**. Write the scope (what counts as the contract surface), what is out of scope, and that it has the same standing as design-decisions.md, here too in one or two sentences
     - How it is divided: one file per target of promises (a module, a group of public APIs, a CLI command, and other units visible from outside). Do not divide by test file, Issue, or unit of work. Add a file only when a new target is created
     - How to write: one table of 「保証｜対応テスト」 per file, one promise per row, written as a declarative sentence. Do not write the source of requirements, history, or design reasons (the canonical design documents hold them). Also list what is not included (UI appearance, screen behavior checked by hand, type checking, development-only checks)
     - How to look up: when listing 「維持する保証」 in an Issue, open the file for the Issue's target. When a test fails, searching the ledger for that test's name finds the row of the broken promise. That promises are kept is confirmed by CI running all tests. Do not set up a mechanism that looks up promises from code files (implementation and test names are not one-to-one, and a machine cannot look them up accurately)
     - Operation: the procedure for changing the ledger. Before a change, read this README and pull the 「維持する保証」 from the files the change touches. When adding, changing, or removing a promise, add, fix, or delete a row in the relevant file's table using the text of the approved guarantee section as is, and fix the corresponding test in the same change. Do not start a file or section per Issue or piece of work. Write promises without tests in Gaps and move them once a test is added. Take inventory of divergence with `guarantee-audit`. An AI touching the ledger later decides its procedure by reading only this README, so operations not written here will not be followed
     - The list of files (`## Files`), and `## Gaps` only when there are promises without tests
   - **The title is `# Guarantee Ledger (Draft)`** (the README's H1). H2s are in English (`## Files`, and `## Gaps` only when present); the body is written in Japanese
   - For each per-target file, name the file after the target (`loader.md`, `cli-export.md`, etc.) and write the target's name in the H1. The content is only tables. For a file with 10 or more rows of promises, set up `##` headings by coherent content (what the promises are about) and put a table under each heading. Put at least 3 rows under one heading, and merge a group with fewer than 3 rows into a nearby heading. Do not mix separate groups that each have 3 or more rows into one heading to even out the counts. Files with fewer than 10 rows have no headings. Make each heading a noun phrase that is the subject of its rows, so that what a promise is about is clear even without a subject in the row. Do not split files (splitting requires repointing references to the file). An Issue that adds rows bringing a file to 10 or more sets up the headings in the same change. Write this rule in the README's "How to write"
   - If another file also has a test with the same name, add its location, as in `test_x` (`tests/example/`), so that searching by the name of a failed test resolves to a single promise row
   - **The guarantee sentence in one table row is the full text of the promise; do not write the body of a declaration outside the table**. If it is written both in body bullets and in a summary table, the summary becomes an abbreviated form, and at approval time it is undecided which sentence to read
   - Write the subject in each table row. It may be omitted if the file deals with only a single function
   - **List only guarantees backed by tests**
   - The `## Gaps` section (README): put it only when there are promises without tests. List, clearly separated from the main body, those that should be guaranteed but have no test (this is mainly what an inventory newly reveals)
   - Do not set up an `## About` at the end. Scope and out-of-scope answer the same question as the purpose at the top, so splitting them into two places leads to only one being fixed and drift
   - After writing, self-check the following before moving to the next step
     - Whether the README's purpose, division, and how-to-write are sentences that make sense to someone opening the ledger for the first time
     - Whether promises for the same target are not split across two files, and are not divided by test file
     - Whether each file has only an H1 and tables (if 10 rows or more, a table per `##` heading of 3 or more rows each), with one promise per row (split rows like "does A, does B, and does C")
     - Whether the README's `## Files` matches the files
4. Approval: report in chat only the file paths and a summary (number of guarantees, missing candidates, borderline sortings), and prompt the user to approve on the files. There are three viewpoints
   - Cut: guarantees not needed
   - Fix: guarantees whose wording is off from intent
   - Add: whether to adopt missing candidates (adopted ones become targets of the next Issue)
   - The user may edit the files directly or instruct in dialogue. In dialogue, the advisor reflects it in the files
5. Adding missing tests: write tests on the spot for the missing candidates adopted at approval
   - The assertion is a transcription of the approved guarantee sentence. Follow the repo's conventions (DI, fakes, test placement)
   - Run the test suite and confirm it is all green, then move the corresponding row from the README's `## Gaps` section to the table in the relevant ledger file (put the test and the ledger update in the same change)
   - **If a test turns red (the implementation does not satisfy the guarantee), do not add the test; file the implementation fix as an ordinary Issue**. Once freedom to touch the implementation arises, it is beyond the scope of inventory
6. Promotion: at the point step 4 (approval) finishes with "this is good" — both when step 5 finished after approving additions, and when there were only cuts/fixes so step 5 was unnecessary — switch the ledger to official operation
   - Change the README title from `# Guarantee Ledger (Draft)` to `# Guarantee Ledger` (remove `(Draft)`)
   - When the `## Gaps` section becomes empty, **delete the whole section** (do not leave a statement that only fills the blank, such as "none at present". If there is nothing, write nothing). If items passed over at approval remain, leave them (that is itself a correct record)
   - Do not commit or push. Leave the changes in the working tree, report the file list and results, and stop (the user reviews the diff and commits). Add to the report that the commit subject should include `guarantee-audit`. `local-issue` uses this subject to find the previous inventory, counts the commits that changed the ledger since then, and prompts the next inventory

Constraints:

- Do not write product code (anything other than tests, such as src/). The only things you may write are `docs/guarantees/`, test files, and (when a red test is found) Issue files
- Assertions of added tests are limited to approved guarantees. Put no unapproved guarantee into either tests or the ledger body
- Only contract-surface guarantees backed by tests go in the ledger body. If you start enumerating internal implementation tests, go back to sorting

## テスト方針（GDD）

Tests secure the ability to change. They are a device for the implementer (実行者) (AI) to notice on its own that it broke something, and do not presume a human who keeps paying attention.

Guarantees (what must not break) are approved by a human in the Issue's guarantee section, and the implementer writes the test implementation. This division of labor is called **Guarantee-Driven Development (GDD)**. It is not that the tests themselves are the truth; they are the approved guarantees written down in executable form. If TDD is the discipline of writing tests first, GDD is the discipline of approving promises first, and the human's job moves from writing tests to approving promises. Repos in the Issue-driven phase (Issueドリブン期) are maintained this way (the phase is declared in each repo's CLAUDE.md).

Weight is decided by risk: thick on the public API and contract surface, thin on internal implementation, and UI and appearance go to the user's manual verification.

A fix comes with a regression test.

External dependencies are received by DI, and tests substitute fakes (do not connect to real services).

Each repo can hold guarantees of its public surface as `docs/guarantees/` (the guarantee ledger).

- **Structure**: an entry `README.md` and one file per target of promises. How it is divided, written, and operated is written in the README (step 3). Only contract-surface guarantees are listed, not internal implementation tests. It has the same standing as design-decisions.md, and a mismatch with the implementation is something to report.
- **Laying**: the first version is laid with the `guarantee-audit` skill. For a new repo, lay it before the readme stage of `repo-ship` only when it is a shared repo with tests (because the README links to the ledger); for an existing repo, lay it as an inventory of existing tests.
- **Following**: thereafter update it in the same PR as the Issue's guarantee section. Divergence between the ledger and tests is detected by periodic inventory with `guarantee-audit`.
- **Scope**: when a new contract surface arises outside the ledger's scope, decide at Issue drafting time whether to bring it into scope (the out-of-scope statement is not grounds for letting it pass).
- **Reachability**: make the ledger reachable from the README (link position follows `repo-ship/reference/readme.md` §7).
- **Gaps section**: record things that should be guaranteed but have no test, with the reason for passing them over, and delete the whole section once empty.

For the ledger, each repo's `docs/guarantees/` is the source of truth, and this placement does not change.
