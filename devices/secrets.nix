{ lib, config, ... }:
let
  secretsRoot = ../secrets;
  catDirs = lib.filterAttrs (name: type: type == "directory") (builtins.readDir secretsRoot);
  # agents (the masking dictionary) has to be decrypted on the home-manager side to a different
  # place than /run/secrets, so a home-manager module declares it separately.
  # Picking it up here would also decrypt the same secret on the system side, a double decryption, so exclude it.
  # Its actual use is Issue 15 (distributing the masking dictionary).
  hmManagedCategories = [ "agents" ];
  categories = lib.subtractLists hmManagedCategories (builtins.attrNames catDirs);
  # List here the categories that should be fixed to binary instead of auto-detected by extension.
  legacyBinaryCategories = [ ];
  detectFormat = cat: filename:
    if builtins.elem cat legacyBinaryCategories then "binary"
    else
      let stem = lib.removeSuffix ".age" filename;
      in
      if lib.hasSuffix ".env" stem then "dotenv"
      else if lib.hasSuffix ".json" stem then "json"
      else "binary";
  genSecretAttrs = cat:
    let
      catDir = secretsRoot + "/${cat}";
      files = builtins.attrNames (builtins.readDir catDir);
      ageFiles = builtins.filter (f: lib.hasSuffix ".age" f) files;
    in
    builtins.listToAttrs (map
      (f: {
        name = "${cat}/${lib.removeSuffix ".age" f}";
        value = {
          sopsFile = catDir + "/${f}";
          format = detectFormat cat f;
          owner = config.secrets.primaryUser;
        };
      })
      ageFiles);
in
{
  options.secrets.primaryUser = lib.mkOption {
    type = lib.types.str;
    default = "user";
    description = "Primary user who owns the decrypted sops secrets";
  };

  config.sops.secrets =
    lib.foldl (acc: cat: acc // (genSecretAttrs cat)) { } categories;
}
