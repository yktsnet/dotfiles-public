# dotfiles-public directory structure

What is where. For how to write code (conventions), see `conventions.md`.
This file shows the structure of this repository itself.

## Top level

```
dotfiles-public/
├── flake.nix          # Flake entry (inputs: nixpkgs / home-manager / nix-darwin / disko, etc.)
├── flake.lock         # Input lock (do not edit)
├── devices/           # Per-device NixOS / nix-darwin configurations
│   ├── common/        # Shared system.nix / home.nix for Linux development machines
│   ├── linux-desktop/
│   ├── macbook/
│   └── secrets.nix / ssh.nix / flake-edit.nix
├── home-manager/      # User environment
│   ├── config/        # Config files to deploy (shared Claude Code instructions)
│   └── modules/       # Reusable modules (Issue-driven shell functions under zsh/)
├── .claude/
│   ├── settings.json  # Permissions (allow/deny), attribution, hook wiring
│   ├── hooks/         # PreToolUse / SessionStart hooks (blocks and injections that deny cannot decide)
│   └── skills/        # Workflow skills (canonical; home-manager deploys them to ~/.claude/skills)
├── secrets/           # sops-encrypted secrets (the files themselves are not tracked)
├── secrets-agents/    # Decryption target for the masking dictionary (only the sample example.md is tracked)
├── context/           # Agent-facing context for this repo (these files)
└── issues/            # Local Issue management (PR records in done/)
```

## Layers

- **Flake layer**: `flake.nix` is the entry point that ties together all device configurations and home-manager.
- **Device layer**: `devices/`. Shared parts go in `common/`, per-device differences in `<device>/`, which import the shared modules.
- **User environment layer**: `home-manager/`. Declaratively manages agent-related items (Claude Code, memory, secrets, tmux session management, and so on).
- **Workflow layer**: `home-manager/modules/zsh/functions/`. The Issue-driven entry point `i` and its helper functions (`aiagent.sh`).
- **Harness layer**: `.claude/`. Blocking is split into two tiers: the deny list in `settings.json` (where prefix matching is enough) and the PreToolUse hooks in `hooks/` (where the command structure or edit target must be judged). `skills/` is canonical, and `home-manager/modules/claude.nix` deploys it to `~/.claude/`.
- **Standards and tools**: the criteria for judgments, and the scripts that carry them out, belong to the skill that uses them (`sops-secrets/scripts/inject.py`, etc.). How rule locations are divided is in the Design section of the README. The publishing criteria are in `.claude/skills/README.md`.
- **Secrets layer**: `secrets/` is ciphertext; `secrets-agents/` is the masking dictionary decrypted on each machine. Agents neither read nor write either one.

## issues/

- `{NN}_{slug}.md`: Issues to implement. The Agent processes those with `status: open`; after completion they remain as `status: close`.
- `done/`: when the implementer (実行者) opens a PR, the Issue is moved here within the same branch, with a record of the PR title, URL, and body added at the top.
