{ config, pkgs, lib, inputs, ... }:

{
  imports = [
    ../common/home.nix
  ];

  home.packages = [
    inputs.claude-history.packages.${pkgs.stdenv.hostPlatform.system}.default
  ];
}
