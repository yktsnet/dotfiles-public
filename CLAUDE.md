# CLAUDE.md

@context/conventions.md
@context/structure.md

Claude Code must treat this file as its highest-priority instructions.

## Phase

This repo is in the Issue-driven phase (Issueドリブン期).

## Workflow
- On startup, check the target Issue (`status: open`) in `issues/`.
- Before implementing, read `context/conventions.md` and `context/structure.md` to learn the conventions and structure.
- Be aware that you are working in the local environment on the `claude/{id}-{branch-slug}` branch (the branch and worktree have already been created by the `i` entry point).
- For implementation, verification, and local commits, follow the steps of the `pr-workflow` skill (`.claude/skills/pr-workflow/SKILL.md`). After implementing and committing, get the verifier's (確認者) verdict; stop for confirmation only when there is something for the user to look at (usability, departures from what was agreed when the Issue was filed, real hardware), and fix what they point out. When there is nothing to look at, or once you get an OK, close the Issue and open a PR. The user performs the merge via `i` or on GitHub.

## Commands
- Flake evaluation check: `nix flake check`
- Format: `nix fmt`
- Zsh syntax check: `zsh -n home-manager/modules/zsh/functions/<file>.sh`

## Architecture essentials
- Nix Flakes centrally manage the macOS (nix-darwin) and Linux (NixOS) development machines. Confine OS differences to `pkgs.stdenv.isDarwin` on the Nix side and to the shims in `home-manager/modules/zsh/functions/os.sh` on the shell side.
- Device definitions are in `devices/` (shared parts in `common/`, per-device in `<device>/`); the user environment is in `home-manager/` (`config/` and `modules/`).
- The Zsh macros supporting the role-separated, Issue-driven workflow are in `home-manager/modules/zsh/functions/`.
- Real secret values are separated into `secrets-agents/` and are not published in the public repo (no reading or writing).

## 検証手段
- Agent-side checks before a PR go only as far as `nix flake check` (detects evaluation errors) and `zsh -n` (syntax check).
- The user performs actual application (`nixos-rebuild` / `darwin-rebuild` / `home-manager switch`) on each device. Describe the steps under `## 検証手順` in the PR.

> Prohibitions and enforcement (blocking rebuild commands, flake.lock edits, secrets reads/writes, git push, and so on) are managed by the deny list in `.claude/settings.json` and the PreToolUse hooks in `.claude/hooks/`. Do not write them in this file.
