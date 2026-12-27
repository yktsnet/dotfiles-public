---
name: skill-dev
description: Placement rules for when you want to create, add, or tidy a new Claude Code skill or subagent definition. Always use before writing a new SKILL.md or `.claude/agents/` definition, as with 「スキルを作って」「これをスキルにして」「skillを追加したい」「subagent にしたい」. Decides first where to put it (dotfiles-managed global vs repo-specific) and at which step to add a subagent.
---

# skill-dev

Before starting to write SKILL.md, decide whether it should be a skill and where to put it.

## 1. Whether to make it a skill

Decide where knowledge goes by what triggers loading it.

| Trigger | Place |
|---|---|
| A short rule that applies every time | One line in CLAUDE.md |
| A procedure or norm whose condition you can state as "when doing ..." | skill (the description declares the activation condition) |
| Judgment criteria and guides | Held by the skill that uses them. The body of `SKILL.md` if only one skill reads them; `reference/` if several skills read them or they are long. Do not cut them out into an independent MD |
| A shared dictionary that rules point to | Put in its own directory and reference by absolute path from CLAUDE.md / skills (e.g. `secrets-agents/`) |
| Non-obvious assumptions, constraints, pitfalls of code | A comment right above that code |
| People's drafts and unsorted thoughts | Outside the harness. Do not have AI read them automatically |

Keep as standalone MD only what cannot belong to a skill (such as an explanation of a mechanism that is part of no procedure), and place it next to the file that uses it.

Migrate when you notice "I handed over this document by hand again". Do not migrate in bulk. Do not extract skill updates automatically either. When you notice drift during work, only propose a change; do not mass-produce unreviewed norms.

## 2. Where to put it

- **Knowledge/procedures used across repos and independent of any repo** (the same kind as `nix-tool-install`)
  → `~/dotfiles/.claude/skills/<name>/SKILL.md`.
  home-manager's activation script (`home-manager/modules/claude.nix`) copies it wholesale
  to `~/.claude/skills/` on every rebuild, making it a global skill common to all repos.
  **Writing directly to `~/.claude/skills/` is not canonical and disappears on the next rebuild**
  (`block-new-skill-md.sh` rejects direct creation).
  It takes effect only after a rebuild, so it may not appear in the list in the current session yet.

- **Procedures specific to the repo, knowledge meaningful only there**
  → that repo's `.claude/skills/<name>/SKILL.md`. Do not put it in dotfiles.

- When unsure, ask "could this procedure be used in another repo". If so, make it global.

## 3. Check for duplicates before creating

Search both global (`~/dotfiles/.claude/skills/`) and the `.claude/skills/` of the repo you are working in,
and confirm there is no similar skill.

## 4. Conventions for frontmatter and content

`block-new-skill-md.sh` checks these at Write time. See the hook itself for details.

```markdown
---
name: sops-secrets
description: Operating procedure for encrypting, decrypting, and re-encrypting secrets with sops / age (secret の暗号化). Use when encrypting a secret, changing `.sops.yaml`, or registering a new device's key.
---
```

- `name` / `description` are required. In description, list activation conditions as "use when doing ...", turning tacit knowledge into a declaration
- The default is `disable-model-invocation: true` (explicit invocation only). Remove it only for skills whose conditions can be put into words and where missing the skill when that condition arises causes an accident. Confirm with the user when removing it
- Among auto-firing skills, **use `paths` to narrow those whose relevant situations can be identified by files**

```yaml
paths:
  - "articles/**"
  - "**/wrangler.jsonc"
```

Why narrow: the list of skill descriptions is kept to about 1% of the model's context length, and when it overflows, **the least often called drop first**. They drop by frequency, not importance, so if you do nothing, important but rarely used skills are the first to go. `disable-model-invocation: true` removes the description from the list, and `paths` makes the skill auto-fire only when handling matching files. Both keep manual invocation by `/name`, so the only price of narrowing too much is that it "does not come up automatically". When in doubt, narrow. Lean toward the default for vendor technical references, and keep with `paths` only those whose stack you actually have repos for.

## 5. Split off exploration for skills that read a lot

In skills that scan everything (inventory, pre-publication check, ledger reconciliation), all the text read stays in the parent's context and eats into the room left for approval round trips. If there are more than a few files to read, hand the reading to a read-only subagent.

- Pass the list of target files and the viewpoints. Have it return only findings (for each, "file:location → what is wrong → quotation of the original text as grounds"). Do not have it return summaries or impressions
- The parent **rereads only the quoted locations to verify**. Do not ask the user for approval based on text you have not read yourself
- Keep editing and approval in the parent. The subagent only reads

`context: fork`, which runs the whole skill in a subagent, has no conversation history and runs in the background, so it does not work for skills that get approval one item at a time. Split off only the reading.

## 6. At which step to add a subagent

Before adding a subagent (a definition in `.claude/agents/`, or one launched within a skill), line up "who makes" and
"who judges" for each step of the work.

- **Add one only at a step where the maker is also the judge.** At a step that another context already checks
  (separation of advisor (相談者) and implementer (実行者), a new session, the user's approval), it only adds a checker and does not reduce oversights
- There are only three reasons to add one: objectivity (separating judging from the maker, as a verifier does), speed (keeping heavy reading and output
  out of the parent; the split reading in 5), and automation (of the checks the user does, offloading those that can be written down and handed over)
- **Pass only the contract.** Pass the Issue file or the list of targets, not the parent's view or explanation. If you pass them, the receiver
  reads with them as a premise, and the separation is pointless
- Do not give a subagent judgments that cannot be written down and handed over (usability, whether it fits the intent); leave them to the user
- Do not let it write (git, `gh`, file editing). Fixing and reporting back to the user are the parent's job
- A subagent cannot call a subagent. If judging requires operating something, the judging subagent does it itself

Decide where to put definitions by the same standard as for skills (2). Those used in several repos go in `~/dotfiles/.claude/agents/`,
and home-manager deploys them to `~/.claude/agents/`.
