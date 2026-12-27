[🇬🇧 English](README.md) | [🇯🇵 日本語](README.ja.md)

# AI-Agent Development Environment as Code

[![CI](https://github.com/yktsnet/dotfiles-public/actions/workflows/ci.yml/badge.svg)](https://github.com/yktsnet/dotfiles-public/actions/workflows/ci.yml)

This repository is a personal development environment that puts the rules AI agents must follow into hooks and settings instead of asking for them in prose, so that they work the same way in every repository and on every machine.

---

## Why

Writing a rule in CLAUDE.md or a skill does not mean it is followed. Long instructions get skimmed, and a skill is not opened unless the agent decides the moment calls for it. A rule placed in one repository does nothing in the next, and a setting on one machine does not exist on another.

So this environment handles enforcement and reach as follows.

- **Enforcement**: when a machine can tell that a rule is being broken, a hook stops the action right before it runs
- **Reach**: the rules have one source, and a rebuild distributes it to every machine. Whichever repository the work starts in, the same rules apply

---

## See it work

Suppose the agent calls the `pip` inside a virtual environment directly by path.

```bash
/tmp/venv/bin/pip install requests
```

[block-non-nix-install.sh](.claude/hooks/block-non-nix-install.sh) stops it before it runs and returns this.

```text
Every device in this fleet is managed by Nix. Direct installs with pip / brew / npm -g / cargo / gem
are not allowed, not even inside a venv. Read the nix-tool-install skill and use nix run / nix shell /
home.nix / the repo's shell.nix as appropriate. For a temporary Python dependency, use for example:
nix-shell -p "python3.withPackages (ps: [ ps.pyyaml ps.fastapi ])" --run '...'
```

**The rejection message gives the reason and the right way to do it.** A rejected agent tries something else, and the rejection message decides what.

What gets stopped is an action, not a string. A command that is only quoted, as in `git commit -m "document pip install"`, passes. A deny rule that matches prefixes misses the call made by path.

---

## How rules travel

```mermaid
flowchart TD
    Src[/"📜 Source of the rules<br/>.claude/ and common.md"/] ==>|rebuild| A["💻 ~/.claude on machine A"]
    Src ==>|rebuild| B["🖥️ ~/.claude on machine B"]
    A --> S(["🤖 Applied to sessions<br/>in every repository"])
    B --> S
    S -.->|writes to another repository| R{{"🔁 Relay hook"}}
    R -.->|applies its rules too| T[/"📁 .claude/ of the target"/]
```

The source is [.claude/](.claude/) and [common.md](home-manager/config/claude/common.md), and [claude.nix](home-manager/modules/claude.nix) copies it to `~/.claude` on every rebuild. An edit to the copy disappears at the next rebuild, so a hook stops direct edits and returns the path of the source.

Claude Code reads repository settings only from the repository it was started in. When a session writes to another repository with `cd` or `git -C`, that repository's own rules do not apply. [relay-target-repo-hooks.sh](.claude/hooks/relay-target-repo-hooks.sh) reads the target from the command and applies its hooks and deny rules as well.

---

## What is enforced

| Rule | Mechanism | What the agent gets back |
|---|---|---|
| Install tools through Nix | [block-non-nix-install.sh](.claude/hooks/block-non-nix-install.sh) | How to install for each purpose |
| Do not edit the distributed `~/.claude` | [block-live-claude-config-edit.sh](.claude/hooks/block-live-claude-config-edit.sh) | The path of the source to edit |
| Do not switch branches in the original checkout | [no-branch-in-checkout.sh](.claude/hooks/no-branch-in-checkout.sh) | How to create a worktree |
| In another repository, follow its rules too | [relay-target-repo-hooks.sh](.claude/hooks/relay-target-repo-hooks.sh) | The repository and the rule that stopped it |
| Open pages for people in a form they can comment on | [route-browser-to-crit.sh](.claude/hooks/route-browser-to-crit.sh) | The command to use |
| Create skills in the agreed place and form | [block-new-skill-md.sh](.claude/hooks/block-new-skill-md.sh) | The right place, or the missing field |
| Check syntax and conventions right after an edit | [static-check.sh](.claude/hooks/static-check.sh) | The error from the check |
| No rebuild, no edits to `flake.lock`, no access to secrets | deny rules in [settings.json](.claude/settings.json) | (stopped only) |

CI runs [tests/](.claude/hooks/tests/) to check that what must be stopped does not get through and that read-only commands are not caught.

---

## Where a rule goes

A new rule goes to the first row that fits, from the top.

| Nature of the rule | Place |
|---|---|
| A command or an edit is enough to tell that it is broken | deny rule or hook |
| A procedure with a single right answer | script |
| Steps and criteria needed only for a certain kind of work | skill |
| A short rule needed in every kind of work | [common.md](home-manager/config/claude/common.md) |

If a hook's message already gives the right way, we don't keep the same rule in prose. Keeping the always-loaded text short makes the remaining rules less likely to be skimmed. The detailed criteria are in [skill-dev](.claude/skills/skill-dev/SKILL.md), and how stale rules are reviewed is in [consolidate-rules](.claude/skills/consolidate-rules/SKILL.md).

---

## Foundation

| Goal | Mechanism |
|---|---|
| The same tools on every machine | One Nix Flake manages macOS and Linux. OS differences are confined to `pkgs.stdenv.isDarwin` and [os.sh](home-manager/modules/zsh/functions/os.sh) |
| Secrets never travel in plaintext | sops (age) ciphertext is distributed through git, and each machine decrypts it with its own key |
| No connection details in issues, PRs or commits | A table that maps real values to `<PLACEHOLDER>` is decrypted to `secrets-agents/`. Agents are not allowed to read it |

---

## Related

| Where | What it tells you |
|---|---|
| [sdlc-kit](https://github.com/yktsnet/sdlc-kit) | The part of the way of working run in this environment that a team repository can adopt: the steps from issue to merge, the verifier, and the phases of guarantee-driven development |
| [mgmt-kit](https://github.com/yktsnet/mgmt-kit) | The part that uses the resulting work and records for hiring, growth and reviews |
| [Zenn: Removing repeated instructions with hooks](https://zenn.dev/yktsnet/articles/202608-claude-code-hooks) (in Japanese) | Why the hooks were made and how their checks are written |
| [Zenn: Guarantee-driven development](https://zenn.dev/yktsnet/articles/202608-guarantee-driven-development) (in Japanese) | The idea that a person first approves what must not break. The steps for marking existing tests are in [guarantee-audit](.claude/skills/guarantee-audit/SKILL.md), and how many each repository has is in the [list of guarantees](docs/guarantees-showcase.md) |

---

## Scope

This is a working example that takes only the layer that makes agents follow rules from dotfiles in daily use. Server, editor and desktop settings are not included.

The machine configurations assume the actual hardware and keys, and the ciphertext in `secrets/` is not included, so the repository is not meant to be cloned and applied to your own machines, and it has no setup steps. CI's `nix flake check` confirms that the published configuration evaluates.
