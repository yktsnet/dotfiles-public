# CLAUDE.md

Claude Code must treat this file as its highest-priority instructions.

## Workflow
- Work on a branch in your own worktree, and open a PR. The user merges it.
- This repo is a generalized copy of the rule-enforcement and distribution layer of dotfiles in daily use. Before adding or removing a skill, hook, module, or setting, check it against the publishing criteria below.

## Publishing criteria

Place a skill, hook, subagent, module, or setting in this repo only when every condition holds.

1. **MECE with `sdlc-kit` and `mgmt-kit`.** This repo holds only the machine and agent-harness layer that a team repo cannot distribute (hooks, shared parsers, multi-agent rule distribution, Nix tooling, and sops secrets). Repo workflows, documentation standards, and GDD phases belong to `sdlc-kit`; evaluation and hiring criteria belong to `mgmt-kit`.
2. **Backs a claim in the README.** Can you name the README section whose claim this file proves? "Useful" or "well made" is not a reason. When the running dotfiles shifts its main mechanism, review and update the README before rejecting new work on this criterion.
3. **Readable without the running environment.** Can someone follow it after stripping real hosts, real data, production paths, and company or personal details?
4. **Worth the ongoing sync cost.** Publishing creates permanent maintenance to track changes in the running dotfiles.

The running dotfiles is the source of truth; this repo is a generalized copy. Remove hostnames, machine-specific paths, and company details before adding a file.

## Commands
- Flake evaluation check: `nix flake check`
- Format: `nix fmt`
- Zsh syntax check: `zsh -n home-manager/modules/zsh/functions/<file>.sh`

## Architecture essentials
- Nix Flakes manage the macOS (nix-darwin) and Linux (NixOS) development machines in one place. Confine OS differences to `pkgs.stdenv.isDarwin` on the Nix side and to the shims in `home-manager/modules/zsh/functions/os.sh` on the shell side.
- Device definitions are in `devices/` (shared parts in `common/`, per-device in `<device>/`); the user environment is in `home-manager/` (`config/` and `modules/`).
- Real secret values are kept apart in `secrets-agents/` and are not published in the public repo (no reading or writing).
- **Harness layer**: `.claude/` is the single source of truth. Blocking is split into two tiers: the deny list in `settings.json` (where prefix matching is enough) and the PreToolUse hooks in `hooks/` (where the command structure or edit target must be judged). `pre-tool-dispatch.sh` runs the matching PreToolUse hooks in parallel and fails closed when a child hook errors or is missing, and `lib/shell_segments.py` parses shell commands once for the hooks.
- **Multi-agent distribution**: `home-manager/modules/claude.nix` deploys `.claude/` and `home-manager/config/claude/common.md` to `~/.claude/`, and `home-manager/modules/antigravity.nix` deploys the same rules, skills, and guards to `~/.gemini/config/plugins/dotfiles/` through `home-manager/config/antigravity/agy-hook-adapter.sh`.
- **Standards and tools**: the criteria for judgments, and the scripts that carry them out, belong to the skill that uses them (`sops-secrets/scripts/inject.py`, etc.). See "Where a rule goes" in the README.
- **Secrets layer**: `secrets/` is ciphertext; `secrets-agents/` is the masking dictionary decrypted on each machine. Agents neither read nor write either one.

## Conventions

- Format Nix with `nix fmt` (formatter). Split attribute sets into modules by purpose and place them in `home-manager/modules/`.
- Put device-specific settings in `devices/<device>/` and assemble them by importing shared modules.
- As a rule, use one file per Zsh function, placed in `home-manager/modules/zsh/functions/`.
- Route OS differences through the shims in `home-manager/modules/zsh/functions/os.sh` (`_is_darwin` / `_sed_i` / `_open` / `_linux_only`). Do not write `uname` / `$OSTYPE` / `sed -i` / `xdg-open` directly in function bodies. Functions that directly touch Linux hardware or systemd start with `_linux_only '<dependency>' || return 1`.
- **Do not apply**: do not run actual application commands such as `nixos-rebuild` / `darwin-rebuild` / `home-manager switch` (the user runs them on each device). Do not edit `flake.lock`.
- **Secrets**: do not read or write the real values in `secrets-agents/`. Do not write specific connection information directly into human-read prose, PRs, or commits; use the `<PLACEHOLDER>`s defined in the `secrets-agents/` dictionary.

## Verification
- Before a PR, the agent checks `nix flake check`, `zsh -n`, all hook tests under `.claude/`, and `python3 .claude/skills/consolidate-rules/scripts/check-refs.py`.
- The user applies the changes (`nixos-rebuild` / `darwin-rebuild` / `home-manager switch`) on each device. Describe the steps under `## Verification steps` in the PR.

> The deny list in `.claude/settings.json` and the PreToolUse hooks in `.claude/hooks/` enforce the prohibitions (blocking rebuild commands, flake.lock edits, secrets reads/writes, git push, and so on). Do not write them in this file.
