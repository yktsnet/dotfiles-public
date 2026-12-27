{ lib, ... }:
# zsh entry point for x86 / NixOS (non-Mac).
# Common base + Linux-specific differences. Import as a home-manager module.
{
  imports = [
    ./common.nix
  ];

  programs.zsh.initContent = lib.mkBefore ''
    # Start ssh-agent and add the key if it is not loaded
    if [ -z "$SSH_AUTH_SOCK" ]; then
      eval "$(ssh-agent -s)" > /dev/null
    fi
    if ! ssh-add -l > /dev/null 2>&1; then
      ssh-add ~/.ssh/id_ed25519 2>/dev/null
    fi
  '';
}
