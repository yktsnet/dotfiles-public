---
name: guarantee-audit
description: Audit of the guarantees (保証) a repo makes. Marks the public-surface behaviors that existing tests pin down with `Guarantee:` comments next to those tests, lists them for the user's approval, and adds the approved missing tests on the spot. Use when first marking guarantees in a repo that has tests, when moving a hand-written ledger docs/guarantees/ to comments, or when you suspect the guarantees no longer say what the tests check.
disable-model-invocation: true
---

A guarantee is written once, as a comment right before the test that keeps it. The comments are the only copy. A script prints the list from them, and only a repo that shows its guarantees to visitors also keeps that list as a file.

```python
# Guarantee: A submitted review cannot be edited until it is returned.
def test_submitted_review_is_locked():
```

`scripts/guarantees.py` in this skill does everything that can be checked without reading. Copy it to `.claude/scripts/guarantees.py` in the target repo, so that other contributors can run it.

| Command | What it does |
|---|---|
| `list` | Prints every guarantee with the test that keeps it. Look one up with `list \| grep -i <word>` |
| `list --write` / `list --check` | Only for a repo that publishes the list: writes it to `docs/guarantees.md` / fails if the file and the comments differ |
| `changed [BASE]` | Lists the guarantees on the base branch whose test or comment this branch touched |
| `changed --approved [BASE]` | The same, leaving out the ones the guarantee section on stdin accounts for. Fails if any are left |
| `match` | Compares the approved guarantee section (stdin) with the comments |

## Steps

1. Look at what the repo has
   - No tests at all: report that the first test comes first, through ordinary work, and stop.
   - A hand-written ledger `docs/guarantees/`: move it (see below)
   - `Guarantee:` comments already present: check only whether each sentence says what its test really checks, and whether public behavior pinned by a test is missing a mark
2. Read every test and mark the ones that pin down the public surface (public API, CLI, distributables, behavior visible from outside). Leave tests of internal implementation unmarked. Ask the user only about surfaces that are hard to place
   - One promise per comment, as a declarative sentence with its subject. If one test keeps several promises, stack the comment lines
   - Write what the test actually checks, not what it should check. Do not write sources, history or design reasons
   - Write in the language of the repo's code comments
3. Write the output of `list` to a temporary file outside the repo
4. Ask for approval on that file. Report in chat only its path, the number of guarantees, the behaviors that should be promised but have no test, and the borderline ones. Give a Japanese translation of any sentence the user has to judge. The user cuts what is not needed, fixes wording that is off from the intent, and picks the missing ones to adopt
5. Write tests for the adopted ones, with the approved sentence as the comment, and run the suite. If a test turns red, the implementation does not keep the promise: remove the test and turn the fix into ordinary work. File the missing ones that were not adopted as Issues only if the user asks
6. If the repo is public and shows its guarantees to visitors, generate the index with `list --write`, link it from the README, and add `list --check` to CI (or to the test suite, if CI already runs it). Then stop with the changes in the working tree. Do not commit

Write only tests and the copied script, plus the index, the CI line and the README link if the list is published. Do not touch product code.

### Moving a hand-written ledger

Move the sentence of each table row to a comment right before every test in its 「対応テスト」 column, translated if the comments are in another language. Turn `## Gaps` rows into Issues after asking the user. Confirm that every row appears in the output of `list`, then delete `docs/guarantees/` in the same change.

## Test policy (GDD)

Tests are a device for the AI to notice on its own that it broke something. They do not presume a human who keeps paying attention.

A human approves the guarantees (what must not break), and the AI writes the tests and the implementation. This division of labor is called **Guarantee-Driven Development (GDD)**. The truth is not the tests themselves but the approved guarantees, which the tests write down in executable form. If TDD is the discipline of writing tests first, GDD is the discipline of approving promises first.

- **Behavior without a `Guarantee:` comment is not a promise and may change without notice**
- Weight is decided by risk: thick on the public surface, thin on internal implementation. UI appearance goes to the user's manual check
- A fix comes with a regression test
- External dependencies are received by DI, and tests substitute fakes (do not connect to real services)

### When a change touches a guarantee

Before the work, show the user a guarantee section and get approval. List only what changes; do not copy the guarantees that stay.

```markdown
- 新たに宣言する保証:
  - `A returned review can be edited again.`
    - 差し戻した評価は、もう一度編集できる
- 変える保証:
  - `Reviews are listed by name.` → `Reviews are listed by due date.`
    - 評価の一覧を、名前順から期限順に変える
- 廃止する保証:
  - `Reviews can be exported as CSV.`
    - CSV の書き出しをやめる
```

Copy the approved sentences to the comments as they are. Before committing, pass the approved section to `match` and to `changed --approved`, and run `list --write` if the repo has `docs/guarantees.md`. Ask the user about anything `changed --approved` lists, and do not open a PR while any are left. If a change touched a test without changing its promise, list the guarantee with the reason, and it is left out:

```markdown
- 触れただけの保証:
  - `Reviews are listed by name.`: added another test after it
```

`changed` does not see fixtures or helpers defined elsewhere, so judge their effect by reading.
