{ ... }:
# zsh entry point for Mac (nix-darwin).
# Common base + macOS-specific differences. Import as a home-manager module.
{
  imports = [
    ./common.nix
  ];
}
