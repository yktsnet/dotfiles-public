[🇬🇧 English](README.md) | [🇯🇵 日本語](README.ja.md)

# AI-Agent Development Environment as Code

[![CI](https://github.com/yktsnet/dotfiles-public/actions/workflows/ci.yml/badge.svg)](https://github.com/yktsnet/dotfiles-public/actions/workflows/ci.yml)

This repository is a personal development environment that puts the rules AI agents must follow into hooks, scripts, and Nix settings instead of asking for them in prose, so that the same guards run in every repository, on every machine, and across multiple agent harnesses.

---

## Why

Writing a rule in `CLAUDE.md` or a skill does not mean it is followed. Long instructions get skimmed, and a skill is not opened unless the agent decides the moment calls for it. A rule placed in one repository does nothing in the next, a setting on one machine does not exist on another, and switching to a different agent CLI leaves the rules behind.

This environment handles enforcement and reach in two ways.

- **Enforcement**: when a machine can tell that a rule is being broken, a hook stops the action right before it runs, or blocks an edit until the required skill has been read.
- **Reach**: the rules have one source, and a rebuild distributes it to every machine and to multiple agent harnesses (Claude Code and Antigravity CLI). Whichever repository the work starts in, the same rules apply.

---

## See it work

Suppose the agent calls `pip` inside a virtual environment directly by path.

```bash
/tmp/venv/bin/pip install requests
```

[block-non-nix-install.sh](.claude/hooks/block-non-nix-install.sh) stops it before it runs and returns this message.

```text
Every device in this fleet is managed by Nix. Direct installs with pip / brew / npm -g / cargo / gem
are not allowed, not even inside a venv. Read the nix-tool-install skill and use nix run / nix shell /
home.nix / the repo's shell.nix as appropriate. For a temporary Python dependency, use for example:
nix-shell -p "python3.withPackages (ps: [ ps.pyyaml ps.fastapi ])" --run '...'
```

**The rejection message gives the reason and the right way to do it.** A rejected agent tries something else, and the rejection message decides what.

What gets stopped is an action, not a string. [shell_segments.py](.claude/hooks/lib/shell_segments.py) splits the shell command into simple commands while dropping quoted text, comments, and heredoc bodies, so `git commit -m "document pip install"` passes while `/tmp/venv/bin/pip install` and installs inside subshells or `bash -c` are caught. A prefix-matching deny rule misses calls made by path.

---

## How rules travel

```mermaid
flowchart TD
    Src[/"📜 Source of the rules<br/>.claude/ and common.md"/] ==>|rebuild| C["💻 ~/.claude<br/>(Claude Code)"]
    Src ==>|rebuild| A["🔌 ~/.gemini/config/plugins/dotfiles<br/>(Antigravity CLI + hook adapter)"]
    C --> S(["🤖 Applied to sessions<br/>in every repository"])
    A --> S
    S -.->|writes to another repository| R{{"🔁 Relay hook"}}
    R -.->|applies its rules too| T[/"📁 .claude/ of the target"/]
```

The source is [.claude/](.claude/) and [common.md](home-manager/config/claude/common.md). On every rebuild, [claude.nix](home-manager/modules/claude.nix) copies it to `~/.claude`, and [antigravity.nix](home-manager/modules/antigravity.nix) bundles the same rules and skills into `~/.gemini/config/plugins/dotfiles` while routing tool calls to the same hooks through [agy-hook-adapter.sh](home-manager/config/antigravity/agy-hook-adapter.sh). An edit to either deployed copy disappears at the next rebuild, so a hook stops direct edits and returns the path of the source.

Claude Code reads repository settings only from the repository it was started in, and Antigravity CLI does not read `.claude/settings.json` directly. When a session writes to another repository with `cd` or `git -C`, that repository's own rules would not apply on their own. [relay-target-repo-hooks.sh](.claude/hooks/relay-target-repo-hooks.sh) resolves the target repository from the command and runs its hooks and deny rules as well.

---

## What is enforced

[pre-tool-dispatch.sh](.claude/hooks/pre-tool-dispatch.sh) runs the matching `PreToolUse` hooks in parallel and fails closed: if a child hook is missing, crashes, or cannot parse the command, the call is blocked instead of silently passing. All command-inspecting hooks share `shell_segments.py`.

| Rule | Mechanism | What the agent gets back |
|---|---|---|
| Install tools through Nix | `block-non-nix-install.sh` | How to install for each purpose |
| Do not edit the deployed `~/.claude` or Antigravity plugin | [block-live-claude-config-edit.sh](.claude/hooks/block-live-claude-config-edit.sh) | The path of the source to edit |
| Read `sops-secrets` before editing secret configs | [require-skill-read.sh](.claude/hooks/require-skill-read.sh) | The skill to load before retrying |
| Do not switch branches in the original checkout | [no-branch-in-checkout.sh](.claude/hooks/no-branch-in-checkout.sh) | How to create a worktree |
| In another repository, follow its rules too | `relay-target-repo-hooks.sh` | The repository and the rule that stopped it |
| Open pages for people in a form they can comment on | [route-browser-to-crit.sh](.claude/hooks/route-browser-to-crit.sh) | The command to use |
| Create skills in the agreed place and form | [block-new-skill-md.sh](.claude/hooks/block-new-skill-md.sh) | The right place, or the missing field |
| Check syntax and Nix/zsh conventions right after an edit | [static-check.sh](.claude/hooks/static-check.sh) | The error from the check |
| No rebuild, no edits to `flake.lock`, no access to secrets | deny rules in [settings.json](.claude/settings.json) | (stopped only) |

CI runs [tests/](.claude/hooks/tests/) to verify that what must be stopped does not get through, that read-only commands pass, and that broken parsers fail closed.

---

## Where a rule goes

A new rule goes to the first row that fits, from the top.

| Nature of the rule | Place |
|---|---|
| A command or an edit is enough to tell that it is broken | deny rule or hook |
| A procedure with a single right answer | script |
| Steps and criteria needed only for a certain kind of work | skill (paired with a hook when skipping it causes damage) |
| A short rule needed in every kind of work | `common.md` |

If a hook's message already gives the right way, we don't keep the same rule in prose. Keeping the always-loaded text short makes the remaining rules less likely to be skimmed. When a skill covers a high-risk target, `require-skill-read.sh` checks the session transcript and blocks edits until the skill is read. The detailed criteria are in [skill-dev](.claude/skills/skill-dev/SKILL.md), and how stale rules are reviewed is in [consolidate-rules](.claude/skills/consolidate-rules/SKILL.md).

---

## Foundation

| Goal | Mechanism |
|---|---|
| The same tools on every machine | One Nix Flake manages macOS and Linux. OS differences stay in `pkgs.stdenv.isDarwin` and [os.sh](home-manager/modules/zsh/functions/os.sh) |
| Secrets never travel in plaintext | sops (age) ciphertext is distributed through git, and each machine decrypts it with its own key |
| No connection details in issues, PRs, or commits | A table that maps real values to `<PLACEHOLDER>` is decrypted to `secrets-agents/`. Agents are not allowed to read it |

---

## Related

The three repositories divide responsibilities without overlap: `dotfiles-public` covers the machine and agent-harness layer, `sdlc-kit` covers team repository workflows, and `mgmt-kit` covers evaluation and hiring.

| Where | What it covers |
|---|---|
| [sdlc-kit](https://github.com/yktsnet/sdlc-kit) | Repository workflows a team can copy in: issue to merge steps, verifiers, documentation standards, and Guarantee-Driven Development (`phase-guarantee`) |
| [mgmt-kit](https://github.com/yktsnet/mgmt-kit) | Using repository output and AI usage records for hiring, growth, and reviews |
| [Zenn: Removing repeated instructions with hooks](https://zenn.dev/yktsnet/articles/202608-claude-code-hooks) (in Japanese) | Why the hooks were made and how their checks are written |
| [Zenn: Guarantee-driven development](https://zenn.dev/yktsnet/articles/202608-guarantee-driven-development) (in Japanese) | Approving what must not break before writing code (public repo counts are in [guarantees-showcase.md](docs/guarantees-showcase.md)) |

---

## Scope

This repository is a working example that takes only the rule-enforcement and distribution layer from dotfiles in daily use. Server, editor, and desktop settings are not included.

The machine configurations assume the actual hardware and keys, and the ciphertext in `secrets/` is not included, so this repository is not meant to be cloned and applied to your own machines, and it has no setup steps. CI runs `nix flake check` and the hook test suite to confirm that the published configuration evaluates and guards behave as tested.
