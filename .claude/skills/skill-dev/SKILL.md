---
name: skill-dev
description: Placement rules for when you want to create, add, or tidy a new Claude Code skill or subagent definition. Always use before writing a new SKILL.md or `.claude/agents/` definition, as with 「スキルを作って」「これをスキルにして」「skillを追加したい」「subagent にしたい」. Decides first where to put it (dotfiles-managed global vs repo-specific) and at which step to add a subagent.
---

# skill-dev

Before starting to write SKILL.md, decide whether it should be a skill and where to put it.

## 1. Whether to make it a skill

Where knowledge goes is decided by what triggers loading it.

| Trigger | Place |
|---|---|
| A short rule in effect every time | One line in CLAUDE.md |
| A procedure or norm whose condition you can state as "when doing ..." | skill (the description becomes the declaration of the activation condition) |
| Judgment criteria and guides | Held by the skill that uses them. The body of `SKILL.md` if only one skill reads them; `reference/` if several skills read them or they are long. Do not cut them out into an independent MD |
| A shared dictionary pointed to from rules | Put in an independent directory and reference by absolute path from CLAUDE.md / skills (e.g. `secrets-agents/`) |
| Non-obvious assumptions, constraints, pitfalls of code | A comment right above that code |
| Human drafts and unorganized thoughts | Outside the harness. Do not have AI read them automatically |

Keep as MD only what cannot be attached to a skill (such as an explanation of a mechanism belonging to no procedure), placed next to the file that uses it.

The trigger for migrating is the moment you notice "I handed over this document by hand again". Do not migrate in bulk. Do not extract skill updates automatically either. When you notice drift during work, only propose; do not mass-produce unreviewed norms.

## 2. Where to put it

- **Knowledge/procedures used across repos and independent of any repo** (the same kind as `local-issue`, `pr-workflow`, `jp-writing`)
  → `~/dotfiles/.claude/skills/<name>/SKILL.md`.
  home-manager's activation script (`home-manager/modules/claude.nix`) copies it wholesale
  to `~/.claude/skills/` on every rebuild, making it a global skill common to all repos.
  **Writing directly to `~/.claude/skills/` is not canonical and disappears on the next rebuild**
  (`block-new-skill-md.sh` rejects direct creation).
  Applying it needs a rebuild, so it may not yet appear in the list in the current session.

- **Procedures specific to the repo, knowledge meaningful only there**
  → that repo's `.claude/skills/<name>/SKILL.md`. Do not put it in dotfiles.

- If unsure, decide by "is there a situation where this procedure is used in another repo?" If it is, global.

## 3. Duplicate check before creating

Search both global (`~/dotfiles/.claude/skills/`) and the `.claude/skills/` of the repo you are working in,
and confirm there is no similar skill.

## 4. Conventions for frontmatter and content

`block-new-skill-md.sh` checks at Write time. See the hook itself for details.

```markdown
---
name: sops-secrets
description: Operating procedure for encrypting, decrypting, and re-encrypting secrets with sops / age (secret の暗号化). Use when encrypting a secret, changing `.sops.yaml`, or registering a new device's key.
---
```

- `name` / `description` are required. Enumerate activation conditions in description as "use when doing ...", turning tacit knowledge into a declaration
- The default is `disable-model-invocation: true` (explicit invocation only). Remove it only for skills whose conditions can be put into words and where failing to read it when the condition occurs causes an accident. Confirm with the user when removing it
- Among auto-firing skills, **narrow those whose use can be stated in terms of files with `paths`**

```yaml
paths:
  - "articles/**"
  - "**/wrangler.jsonc"
```

Why narrow: the list of skill descriptions is kept to about 1% of the model's context length, and when it overflows, **those called least often drop first**. The order of dropping is by frequency, not importance, so left alone, important skills used rarely get thinned first. `disable-model-invocation: true` removes the description from the list; `paths` auto-fires it only when handling matching files. Manual invocation with `/name` remains for both, so the cost of narrowing too much is only that it "does not come up automatically". If unsure, lean toward narrowing. Lean vendor technical references to the default, and keep with `paths` only those for stacks you actually have repos for.

## 5. For skills with a large reading load, separate the exploration

For skills involving a full scan (inventory, pre-publication inspection, ledger cross-checking), the text read stays in the parent's context as is and cuts into what remains for approval round trips. If the reading exceeds a few files, hand it off to a read-only subagent.

- What to pass is the list of target files and the viewpoints. What to have returned is only findings (for each, "file:location → what is wrong → quotation of the original text as grounds"). Do not have it return summaries or impressions
- The parent **rereads only the quoted locations to verify**. Do not ask the user for approval on the grounds of original text you have not read
- Keep editing and approval in the parent. The subagent only reads

`context: fork`, which runs the whole skill on the subagent side, has no conversation history and runs in the background, so it cannot be used for skills that take approval one at a time. Separate only the reading.

## 6. At which step to add a subagent

Before adding a subagent (a definition in `.claude/agents/`, or one launched within a skill), line up "who makes" and
"who judges" for each step of the work.

- **Add it only at steps where the judge is the same as the maker.** Adding it at a step already checked by a separate context (separation of advisor (相談者) and implementer (実行者), a new session,
  user approval) only increases checkers and does not reduce oversights
- There are only three reasons to add one: objectivity (separating judgment from the maker; `issue-verifier`), speed (keeping heavy reading or output out of
  the parent; the separation of reading in 5, `screen-operator`), and automation (removing, of the checks the user carries, those that can be written and handed over)
- **Pass only the contract.** Pass the Issue file or the list of targets, not the parent's view or explanation. If passed, the receiver
  reads on that premise and the separation loses meaning
- Judgments that cannot be written and handed over (usability, whether it fits intent) are not passed to a subagent but left to the user
- Do not let it write (git, `gh`, file editing). Fixing and returning to the user is the parent's job
- A subagent cannot call a subagent. If judgment needs operation, the judging subagent operates itself

Decide where to put a definition by the same criteria as skills (2). Put ones used by several repos in `~/dotfiles/.claude/agents/`, and
home-manager deploys them to `~/.claude/agents/`.
