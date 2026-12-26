---
name: repo-ship
description: Get a repo into a publishable shape (リポの公開準備). Proceeds through five stages — scaffolding (category, hygiene, LICENSE, CLAUDE.md, CI) → README → English README → making Public → About and topics — reading each stage's criteria from reference. Use when asked for any of composing a new repo that now has working code, pre-publication inspection of an existing repo, creating or updating a README, syncing the English version, making it Public, or setting About.
disable-model-invocation: true
---

# repo-ship

This writes the order of stages that get a repo into a publishable shape, and judgments that cross stages. Each stage's criteria and procedure are in `reference/`; read only the file for the stage you are now working on.

## Stage order

| Stage | Read | Do |
|---|---|---|
| scaffold | `reference/scaffold.md` (CI/CD is `reference/cicd.md`) | Decide category and verification method, set up hygiene, LICENSE, CLAUDE.md, CI, and put a one-sentence core message in the README |
| readme | `reference/readme.md` | Judge the type and write the README as a single claim |
| i18n | `reference/i18n.md` | Create or sync English versions of the top README and important documents |
| publish | `reference/publish.md` | Scan the full history for secrets and make it Public |
| about | `reference/about.md` | Set About and topics from the README |

The order is fixed; do not re-judge it each time. Decide scaffolding and core message first, and write the README in earnest afterwards. Translate the English version after the Japanese README has settled (translating first means doing it twice).

`guarantee-audit` is outside this order. Insert it before readme only for shared repos that have tests (because the README links to the index of guarantees).

## Choosing a stage

- When given a stage name as `/repo-ship <stage>`, start from that stage. Pass arguments after the name to that stage (such as the target path for i18n)
- With no stage name, judge the next stage from the repo's state, tell the user in a few words which stage you will start from, and proceed. Guide: scaffold if there is no CLAUDE.md, LICENSE, or core message; readme if the README is only one sentence; i18n if `README.en.md` is missing or old; publish if Private; about if About is empty
- When one stage finishes, stop and ask the user whether to go on to the next. If asked to proceed through them together, do not stop. Confirmation of whether publishing is OK at publish follows `reference/publish.md` §3

## Shared repos

A shared repo is a repo developed by someone other than the owner, or a repo you have people use (deploy it, or distribute it for installation). Anything else is an owner-only repo. This is decided separately from whether it is Public.

| Scaffolding | Shared repo | Owner-only repo |
|---|---|---|
| `.claude/settings.json` | Put it | Do not. The force push deny and attribution are applied by user settings (`~/.claude/settings.json`). Write how to work in a few lines in CLAUDE.md |
| dependabot, auto-merge, ruleset | Add if there is CI | Do not add. Update PRs just pile up |
| Guarantees marked next to the tests (`guarantee-audit`) | Mark them if there are tests | Do not |

## Do not commit

In every stage, leave changes in the working tree, summarize the diff, and stop. Run commit and push only when the user instructs. `gh repo edit --visibility` in publish and `gh repo edit` in about are the body of stages that change repo settings, so run them following the stage procedure.
