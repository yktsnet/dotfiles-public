# CLAUDE.md

@context/conventions.md
@context/structure.md

Claude Code must treat this file as its highest-priority instructions.

## Workflow
- Before changing anything, read `context/conventions.md` and `context/structure.md` to learn the conventions and structure.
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

## 検証手段
- Agent-side checks before a PR go only as far as `nix flake check` (detects evaluation errors) and `zsh -n` (syntax check).
- The user performs actual application (`nixos-rebuild` / `darwin-rebuild` / `home-manager switch`) on each device. Describe the steps under `## 検証手順` in the PR.

> Prohibitions and enforcement (blocking rebuild commands, flake.lock edits, secrets reads/writes, git push, and so on) are managed by the deny list in `.claude/settings.json` and the PreToolUse hooks in `.claude/hooks/`. Do not write them in this file.
