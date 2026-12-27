{ lib, config, ... }:
let
  secretsRoot = ../secrets;
  catDirs = lib.filterAttrs (name: type: type == "directory") (builtins.readDir secretsRoot);
  # agents (the masking dictionary) must be decrypted by home-manager to somewhere other than
  # /run/secrets, so a home-manager module declares it separately.
  # Picking it up here too would decrypt the same secret twice, so exclude it.
  # Issue 15 (distributing the masking dictionary) is what uses it.
  hmManagedCategories = [ "agents" ];
  categories = lib.subtractLists hmManagedCategories (builtins.attrNames catDirs);
  # Categories listed here are always binary instead of auto-detected by extension.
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
