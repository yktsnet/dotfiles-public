---
name: nix-tool-install
description: Procedure for when you want to install a new CLI tool or package (「ツールを入れたい」). Always use before typing brew install / npm -g / pip install --user and the like. All devices are Nix-managed (nix-darwin / NixOS + home-manager), and installing with package managers outside Nix is prohibited.
disable-model-invocation: true
---

# nix-tool-install

All devices in the fleet are under Nix management. Always introduce tools via Nix, and **do not install into the system with Homebrew, npm -g, pip install --user, cargo install, etc.** (reaching for brew before `nix search` is the typical mistake).

This prohibition is mechanically blocked by `.claude/hooks/block-non-nix-install.sh` at PreToolUse, and the rejection message leads to this skill.

## Procedure

### 1. Judge the lifetime of the use

| Use | Install destination |
|---|---|
| Just once, right now (no prospect of further use) | `nix run nixpkgs#<pkg> -- <args>` or `nix shell nixpkgs#<pkg>` (no config change) |
| **Development tool used repeatedly (this is the default)** | `home.packages` in `devices/<device>/home.nix` |
| Routinely used on all GUI devices | `home.packages` in `devices/common/home.nix` |
| Repo-specific runtime dependency (also needed by others who clone it) | That repo's `shell.nix` (or a flake devShell) |

Check the target device with `hostname -s`.

If unsure, home.nix. `nix run` / `nix shell` are disposable, and temporarily launching the same tool again and again is inefficient (eval runs every time). shell.nix is not "a place for your own tools"; use it only for the repo's reproducibility (what others need to clone and run it).

### 2. Confirm the package name

```bash
nix search nixpkgs <tool> 2>/dev/null | head
```

If it is not in nixpkgs, report that to the user and ask for instructions (do not add flake inputs or overlays on your own here).
Once it is decided to write a derivation and add it, use [reference/nix-packaging.md](reference/nix-packaging.md) for how to write it per language and how to wire it.

### 3. Apply

- **Temporary use**: `nix run` / `nix shell` can be used as is. No apply work
- **shell.nix**: after editing, re-entering `nix-shell` applies it
- **home.nix**: go as far as editing, and ask the user to rebuild
  - macOS: `sudo darwin-rebuild switch --flake ~/dotfiles#<host>`
  - NixOS: `sudo nixos-rebuild switch --flake ~/dotfiles#<host>`
  - rebuild requires sudo, so the Agent does not run it. Present what was edited and the command above, and stop

## When a temporary dependency is needed

When a Python package or the like is needed only for verification, bring it in with a disposable environment.

```bash
nix-shell -p "python3.withPackages (ps: [ ps.pyyaml ps.fastapi ])" --run '...'
```

## Cautions

- dotfiles changes are to be committed. After editing, tell the user along with the rebuild request
- What is under `~/.claude/` (settings.json / CLAUDE.md / skills / hooks) is also copied by `home-manager/modules/claude.nix` from this repo's `.claude/`. Make permanent changes in this area on the repo side (`.claude/hooks/block-live-claude-config-edit.sh` blocks direct edits)
