# dotfiles-public development conventions

Common rules for writing and editing code (how to write it). For the directory layout, see `structure.md`.

## 1. Tech stack
- **Nix Flakes**: unified management of NixOS (GUI and headless VPS) and macOS (nix-darwin).
- **home-manager**: declaratively manages the user environment (TUI toolchain and dotfiles).
- **Zsh**: shell macros for the Issue-driven workflow (`home-manager/modules/zsh/functions/`).

## 2. Code style
- Keep Nix consistent with `nix fmt` (formatter). Split attribute sets into modules by purpose and place them in `home-manager/modules/`.
- Put device-specific settings in `devices/<device>/` and assemble them by importing shared modules.
- As a rule, use one file per Zsh function, placed in `home-manager/modules/zsh/functions/`.
- Route OS differences through the shims in `home-manager/modules/zsh/functions/os.sh` (`_is_darwin` / `_sed_i` / `_open` / `_linux_only`). Do not write `uname` / `$OSTYPE` / `sed -i` / `xdg-open` directly in function bodies. Functions that directly touch Linux hardware or systemd start with `_linux_only '<dependency>' || return 1`.

## 3. File editing strategy
- **Wide rewrites**: when there are many places to change (rule of thumb: 10 or more, or over 20% of the file), do not repeat `str_replace`; write out the whole file at once with `bash` (`cat > path << 'EOF'` and the like).
- **Local fixes**: use the tool only for fixes within a few lines.
- **Static checks**: for Nix changes, detect evaluation errors with `nix flake check`. For Zsh changes, check syntax with `zsh -n <file>`.
- **Do not apply**: do not run actual application commands such as `nixos-rebuild` / `darwin-rebuild` / `home-manager switch` (the user runs them on each device). Do not edit `flake.lock`.
- **Secrets**: do not read or write the real values in `secrets-agents/`. Do not write specific connection information directly into human-read prose, PRs, or commits; use the `<PLACEHOLDER>`s defined in the `secrets-agents/` dictionary.
