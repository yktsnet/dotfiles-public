---
name: nix-tool-install
description: Procedure for when you want to install a new CLI tool or package (「ツールを入れたい」). Always use before typing brew install / npm -g / pip install --user and the like. All devices are Nix-managed (nix-darwin / NixOS + home-manager), and installing with package managers outside Nix is prohibited.
disable-model-invocation: true
---

# nix-tool-install

Every device in the fleet is managed by Nix. Always add tools through Nix; **do not install into the system with Homebrew, npm -g, pip install --user, cargo install, etc.** (reaching for brew before `nix search` is the typical mistake).

`.claude/hooks/block-non-nix-install.sh` enforces this ban at PreToolUse, and its rejection message points to this skill.

## Procedure

### 1. Decide how long you need it

| Use | Where to install |
|---|---|
| One-off, right here and now (no expected later use) | `nix run nixpkgs#<pkg> -- <args>` or `nix shell nixpkgs#<pkg>` (no configuration change) |
| **Development tool used repeatedly (this is the default)** | `home.packages` in `devices/<device>/home.nix` |
| Used routinely on all GUI devices | `home.packages` in `devices/common/home.nix` |
| Repo-specific runtime dependency (also needed by others who clone it) | That repo's `shell.nix` (or a flake devShell) |

Check the target device with `hostname -s`.

When in doubt, use home.nix. `nix run` / `nix shell` are throwaway, and launching the same tool temporarily over and over is inefficient (eval runs every time). shell.nix is not "your own tool shed"; use it only for the repo's reproducibility (what others need after cloning to run it).

### 2. Check the package name

```bash
nix search nixpkgs <tool> 2>/dev/null | head
```

If it is not in nixpkgs, tell the user and ask how to proceed (do not add flake inputs or overlays on your own here).
Once you decide to add it with a derivation, see [reference/nix-packaging.md](reference/nix-packaging.md) for how to write it per language and how to wire it in.

### 3. Apply

- **Temporary use**: `nix run` / `nix shell` work as is. No apply step
- **shell.nix**: after editing, re-entering `nix-shell` applies it
- **home.nix**: make the edit and ask the user to rebuild
  - macOS: `sudo darwin-rebuild switch --flake ~/dotfiles#<host>`
  - NixOS: `sudo nixos-rebuild switch --flake ~/dotfiles#<host>`
  - Rebuild needs sudo, so the Agent does not run it. Show the edit and the command above, and stop

## When a temporary dependency is needed

If you need a Python package or the like only for verification, pull it into a throwaway environment.

```bash
nix-shell -p "python3.withPackages (ps: [ ps.pyyaml ps.fastapi ])" --run '...'
```

## Cautions

- Changes to dotfiles need to be committed. After editing, tell the user when you ask for the rebuild
- `home-manager/modules/claude.nix` also copies what is under `~/.claude/` (settings.json / CLAUDE.md / skills / hooks) from this repo's `.claude/`. For permanent changes there, edit the repo side (`.claude/hooks/block-live-claude-config-edit.sh` blocks direct edits)
