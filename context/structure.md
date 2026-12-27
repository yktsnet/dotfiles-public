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
│   └── modules/       # Reusable modules (shell shims under zsh/)
├── .claude/
│   ├── settings.json  # Permissions (allow/deny), attribution, hook wiring
│   ├── hooks/         # PreToolUse / PostToolUse hooks (blocks and checks that deny cannot decide)
│   └── skills/        # Skills (canonical; home-manager deploys them to ~/.claude/skills)
├── secrets/           # sops-encrypted secrets (the files themselves are not tracked)
├── secrets-agents/    # Decryption target for the masking dictionary (only the sample example.md is tracked)
├── context/           # Agent-facing context for this repo (these files)
└── issues/            # Records of past Issues (done/)
```

## Layers

- **Flake layer**: `flake.nix` is the entry point that ties together all device configurations and home-manager.
- **Device layer**: `devices/`. Shared parts go in `common/`, per-device differences in `<device>/`, which import the shared modules.
- **User environment layer**: `home-manager/`. Declaratively manages agent-related items (Claude Code, secrets, tmux session management, and so on).
- **Harness layer**: `.claude/`. Blocking is split into two tiers: the deny list in `settings.json` (where prefix matching is enough) and the PreToolUse hooks in `hooks/` (where the command structure or edit target must be judged). `skills/` is canonical, and `home-manager/modules/claude.nix` deploys it to `~/.claude/`.
- **Standards and tools**: the criteria for judgments, and the scripts that carry them out, belong to the skill that uses them (`sops-secrets/scripts/inject.py`, etc.). How rule locations are divided is in 「Where a rule goes」 of the README. The publishing criteria are in `.claude/skills/README.md`.
- **Secrets layer**: `secrets/` is ciphertext; `secrets-agents/` is the masking dictionary decrypted on each machine. Agents neither read nor write either one.
