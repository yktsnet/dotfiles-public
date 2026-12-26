# scaffold: set up the scaffolding

This holds the criteria and procedure for a repo's scaffolding. The design intent is three points. **The hygiene line is uniform across all repos; scaffolding is added only to shared repos** (even light repos meet the minimum line. Do not layer onto a repo what user settings suffice for). **Write prohibitions in settings and keep instruction files short**. **Give the Agent a means of verification and have it self-check before a PR**.

The CI/CD criteria are in `cicd.md` (also read the Deploy section of `readme.md`). Operation around Issues is the domain of the `local-issue` Skill, README content of the readme stage (`readme.md`), and diagrams of the `mermaid-diagram` Skill; do not touch them at this stage.

Run it on a repo with working source code. Even for a new repo, compose it after the first code exists. At a stage without code, neither category nor verification method can be read.

## 1. Settle the context

Read from existing source code and settings. **For items that cannot be read, do not fill them by guessing; always ask the user.** Do not use arguments.

| Item | Possible values | Affects |
|---|---|---|
| Category | Config / Logic / Web / Tool | deny/allow, verification method, CI |
| Visibility | Public / Private | LICENSE, need for CI |
| Sharing | Shared / owner-only | Need for settings.json, pr-workflow, dependabot, ruleset, guarantee ledger |
| Stack | e.g. Go+Vue / Python+React / Astro / Nix | Commands, conventions, CI steps |
| Verification method | e.g. `make test` / `nix flake check` | CLAUDE.md, CI |

Whether it is shared follows 「Shared repos」 in `../SKILL.md`.

Verification methods by category. Not necessarily tests; it is enough to have at least one path to confirm "my change is not broken".

| Category | Verification method |
|---|---|
| Config (IaC, dotfiles) | Syntax check (`flake check`, `zsh -n`, `py_compile`, etc.) |
| Logic (batch, resident, analysis) | Syntax check + import/caller check. Dry run if possible. Run tests if any |
| Web (API, site) | Type check + test |
| Tool (automation, Agent-driven) | Syntax check. Strongly restrict commands with side effects |

Choose verification methods that **run without additional installation**. No global installs (`pip install`, `npm install -g`, etc.). Bring in non-standard tools with `nix-shell -p {pkg} --run "..."`. Leave checks not completed on the Agent side (deploy, browser, production behavior) to the user by writing them under `## 検証手順` in the PR.

## 2. Lay the layers

| Layer | Content | Applies to |
|---|---|---|
| Layer 1 accident prevention | `.claude/settings.json` deny + attribution (PreToolUse hooks for those needing judgment of actions) | Shared repos |
| Layer 2 operating base | CLAUDE.md / context/ + verification method | All repos where an Agent runs |
| Layer 3 public verification | CI (`cicd.md`) | Public or with auto-deploy |

### Layer 1: settings.json

Check in `.claude/settings.json` (`.local.json` is for gitignored personal overrides). The templates are `settings-json-{type}.json`.

- **deny (common)**: block only `git push --force *` and `git push -f *`. Do not block `git push origin main` itself. The division that the implementer (実行者) neither pushes to main nor merges is already set in `pr-workflow`, so do not lay the same prohibition twice
- **deny (added per category)**: Config = apply commands (`*-rebuild *`, etc.), secret reads/writes, lock file edits / Logic = production startup, external side effects (real orders, real sends, real billing) / Web = deploy CLIs (`wrangler`, etc.) / Tool = side-effect commands according to role. Do not let the Agent hold the deploy path (`ssh` and `rsync` too for repos where a setup distributing to remotes remains)
- **allow (common)**: `Bash(git *)`, `Bash(gh pr *)`. deny takes priority for push, so they coexist. To have things outside the repo read (secret dictionaries, etc.), add to `permissions.additionalDirectories`
- **allow (per category)**: Config = parsers and syntax checks / Logic = language runtimes (block production commands individually by deny) / Web = `npm run *`, test runners, build CLIs
- **attribution**: `{ "commit": "", "pr": "" }`. The Agent is a tool, not a co-author

deny only looks at string prefixes. If what you want to prohibit is an action rather than a string, judge it with a PreToolUse hook (how to write one is in this repo's `.claude/hooks/README.md`).

In repos with typed languages, add the LSP plugin (`claude plugin install {lang}-lsp@claude-plugins-official`; provide the language server itself on the Nix side). It can narrow down by symbol before string search, so the larger the repo, the more context is saved. The gain is small for Nix and zsh.

### Layer 2: CLAUDE.md and context/

Write by reading the actual code. There is no template.

| Deliverable | What to write |
|---|---|
| `CLAUDE.md` | `@` imports of the files put in `context/`, commands that actually work (setup / dev / build / verification), architecture essentials, verification method. 200 lines or fewer |
| `context/conventions.md` | Naming rules and code conventions read from the actual code. Not a listing of generic rules ("follow PEP8", etc.) but **judgments specific to this repo** |
| `context/structure.md` | Directory structure, data flow, and layering of **files that actually exist** |
| `context/domain.md` | What exists in this repo's world. **Names and boundaries** of entities, processing stages, and information sources (what may be put on what, and what may not). If there is a `PLAN.md`, move its concept definitions. Do not create it if there is effectively only one concept |

**What not to write** in CLAUDE.md: prohibitions and enforcement (→ deny), attribution (→ settings.json), lengthy specifications, secret information (→ write only the instruction to refer to `secrets-agents/`).

Create each file in `context/` only when there is nowhere else for it.

- In a repo whose README explains the structure file by file (an internal repo with no external readers), do not create `structure.md`. Point to the README from CLAUDE.md. Holding the structure explanation in two places means only one gets fixed and they diverge
- If only one file would go in `context/`, do not create the directory; write directly in CLAUDE.md
- Load files put in `context/` from CLAUDE.md with `@`. A file not loaded gets old without anyone fixing it

`domain.md` writes not structure but **distinctions**. If `structure.md` is "how it flows", `domain.md` is "why A and B are treated as different things".

`.claude/`, `CLAUDE.md`, `context/`, and `issues/` are tracked even in public repos (only `.claude/settings.local.json` is ignored).

## 3. Tidy file hygiene

- **Leave no 0-byte or placeholder-only files.** The only exception is `.gitkeep` when the directory's existence itself is part of the structure
- **Do not track build outputs.** Build binaries, `dist/`, `*.db`, `node_modules/`, `.env`. Track originals (config JSON, etc.) and ignore DBs and build assets generated from them
- **Put a LICENSE (Public).** Without it, all rights are legally reserved. Verify down to the `Copyright` year and owner
- **`.gitignore` has only the lines that stack needs.** Leave no boilerplate from other stacks. Leave no duplicate lines. Cover OS files, dependencies, build outputs, local DBs, and `.env`. Do not overwrite an existing `.gitignore`; add the common lines of `gitignore-base.txt` if missing
- **Ignore `.env` and put `.env.example` (keys only).** The production `.env` on the host side is outside the repo's scope (`cicd.md`)
- **Do not write specific connection information directly in prose.** Use the `<PLACEHOLDER>`s of `secrets-agents/`

## 4. Generate from templates

Fill only the `<!-- FILL: description -->` spots of the template and change nothing else by a single character (remove the FILL comment itself from the output).

| Template (this directory) | Output |
|---|---|
| `settings-json-{type}.json` | `.claude/settings.json` (JSON cannot have comments. Add stack-specific lines to allow; do not change deny or attribution) |
| `gitignore-base.txt` | `.gitignore` |
| `license-mit.txt` | `LICENSE` (Public only) |
| `dependabot-base.yml` | `.github/dependabot.yml` (only shared repos with CI) |
| `dependabot-auto-merge.yml` | `.github/workflows/dependabot-auto-merge.yml` (same. Operation is `cicd.md` §6) |

In shared repos, `cp` the canonical file (this repo's `.claude/skills/pr-workflow/SKILL.md`; in a running environment, the one home-manager placed in `~/.claude/skills/`) as is to `.claude/skills/pr-workflow/SKILL.md` (it has no FILL and is designed to delegate the verification method to the repo's CLAUDE.md). Also create `issues/done/.gitkeep`. In owner-only repos, writing how to work in a few lines in CLAUDE.md is enough.

## 5. Deterministic checks

After generating or fixing, check mechanically and report the results in a table. Use this table for inspection before push / publishing too.

```
[ ] LICENSE present, year/owner correct (Public)
[ ] No 0-byte/placeholder-only files (excluding idioms such as .gitkeep/__init__.py)
[ ] No build outputs among tracked files (bin/dist/db/node_modules/.env) (git ls-files)
[ ] No leftovers from unrelated stacks or duplicate lines in .gitignore
[ ] .env not tracked + .env.example present (when .env is used)
[ ] CLAUDE.md present and non-empty. If context/ exists, each file is loaded from CLAUDE.md with @
[ ] A one-sentence core message directly under the README's H1 (form is readme.md §3). If none, judge the type (same §1) and write one sentence. Write no further sections (the readme stage fleshes it out before publish)
[ ] CI present (when Public / auto-deploy)
[ ] No secrets written directly in prose, commits, or PRs
```

In shared repos, also check the following.

```
[ ] .claude/settings.json present (valid JSON, push --force/-f in deny, attribution empty)
[ ] skills/pr-workflow/SKILL.md present and non-empty
[ ] If there is CI, dependabot.yml (grouping + cooldown for registry ecosystems and github-actions) + auto-merge workflow (cicd.md §6)
```
