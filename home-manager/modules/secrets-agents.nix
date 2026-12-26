{ config, lib, ... }:
let
  # secrets/agents/*.age is the masking dictionary (real value <-> placeholder) used for prose in Issues and PRs.
  # The masking rule in the global CLAUDE.md fixes the lookup location to secrets-agents/ inside the repo,
  # so decrypt there in plaintext instead of /run/secrets. The destination is in .gitignore and never enters git.
  #
  # It used to be gitignored plaintext, so the dictionary existed on only one machine, and writing an Issue/PR
  # on another device meant writing without knowing what to hide. This is solved by putting the ciphertext
  # on the git path and having each machine decrypt it with its own age key.
  #
  # devices/secrets.nix (system side) excludes the agents category (to avoid double decryption).
  # This module applies via home-manager on the GUI devices that import it, such as macbook and linux-desktop.
  secretsDir = ../../secrets/agents;
  ageFiles =
    if builtins.pathExists secretsDir then
      builtins.filter (lib.hasSuffix ".age")
        (builtins.attrNames (builtins.readDir secretsDir))
    else
      [ ];
  dictDir = "${config.home.homeDirectory}/dotfiles/secrets-agents";
in
{
  sops.secrets = builtins.listToAttrs (map
    (f:
      let stem = lib.removeSuffix ".age" f; in
      {
        name = "agents/${stem}";
        value = {
          sopsFile = secretsDir + "/${f}";
          format = "binary";
          path = "${dictDir}/${stem}";
          mode = "0400";
        };
      })
    ageFiles);
}
