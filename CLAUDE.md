# CLAUDE.md

Claude Code must treat this file as its highest-priority instructions.

## Workflow
- Work on a branch in your own worktree, and open a PR. The user merges it.
- This repo is a generalized copy of a running dotfiles. Before adding a skill, hook, or setting, check it against 「公開の基準」 in `.claude/skills/README.md`.

## Commands
- Flake evaluation check: `nix flake check`
- Format: `nix fmt`
- Zsh syntax check: `zsh -n home-manager/modules/zsh/functions/<file>.sh`

## Architecture essentials
- Nix Flakes centrally manage the macOS (nix-darwin) and Linux (NixOS) development machines. Confine OS differences to `pkgs.stdenv.isDarwin` on the Nix side and to the shims in `home-manager/modules/zsh/functions/os.sh` on the shell side.
- Device definitions are in `devices/` (shared parts in `common/`, per-device in `<device>/`); the user environment is in `home-manager/` (`config/` and `modules/`).
- Real secret values are separated into `secrets-agents/` and are not published in the public repo (no reading or writing).

- **Harness layer**: `.claude/`. Blocking is split into two tiers: the deny list in `settings.json` (where prefix matching is enough) and the PreToolUse hooks in `hooks/` (where the command structure or edit target must be judged). `skills/` is canonical, and `home-manager/modules/claude.nix` deploys it to `~/.claude/`.
- **Standards and tools**: the criteria for judgments, and the scripts that carry them out, belong to the skill that uses them (`sops-secrets/scripts/inject.py`, etc.). How rule locations are divided is in 「Where a rule goes」 of the README. The publishing criteria are in `.claude/skills/README.md`.
- **Secrets layer**: `secrets/` is ciphertext; `secrets-agents/` is the masking dictionary decrypted on each machine. Agents neither read nor write either one.

## Conventions

- Keep Nix consistent with `nix fmt` (formatter). Split attribute sets into modules by purpose and place them in `home-manager/modules/`.
- Put device-specific settings in `devices/<device>/` and assemble them by importing shared modules.
- As a rule, use one file per Zsh function, placed in `home-manager/modules/zsh/functions/`.
- Route OS differences through the shims in `home-manager/modules/zsh/functions/os.sh` (`_is_darwin` / `_sed_i` / `_open` / `_linux_only`). Do not write `uname` / `$OSTYPE` / `sed -i` / `xdg-open` directly in function bodies. Functions that directly touch Linux hardware or systemd start with `_linux_only '<dependency>' || return 1`.
- **Do not apply**: do not run actual application commands such as `nixos-rebuild` / `darwin-rebuild` / `home-manager switch` (the user runs them on each device). Do not edit `flake.lock`.
- **Secrets**: do not read or write the real values in `secrets-agents/`. Do not write specific connection information directly into human-read prose, PRs, or commits; use the `<PLACEHOLDER>`s defined in the `secrets-agents/` dictionary.

## 検証手段
- Agent-side checks before a PR go only as far as `nix flake check` (detects evaluation errors) and `zsh -n` (syntax check).
- The user performs actual application (`nixos-rebuild` / `darwin-rebuild` / `home-manager switch`) on each device. Describe the steps under `## 検証手順` in the PR.

> Prohibitions and enforcement (blocking rebuild commands, flake.lock edits, secrets reads/writes, git push, and so on) are managed by the deny list in `.claude/settings.json` and the PreToolUse hooks in `.claude/hooks/`. Do not write them in this file.
