{ pkgs, lib, config, ... }:
let
  # A store path for the same reason as in claude.nix (with a raw path string, content changes would not change the generation)
  claudeSrc = ../../.claude;
  guideDir = ../config/claude;
  agyDir = ../config/antigravity;
  home = config.home.homeDirectory;

  runtimePath = lib.concatStringsSep ":" [
    (lib.makeBinPath [ pkgs.jq pkgs.coreutils pkgs.gnugrep pkgs.gnused pkgs.gawk pkgs.perl pkgs.python3 pkgs.git ])
    "${home}/.nix-profile/bin"
    "/etc/profiles/per-user/${config.home.username}/bin"
    "/run/current-system/sw/bin"
    "/run/wrappers/bin"
    "/usr/bin"
    "/bin"
  ];

  adapter = pkgs.writeScript "agy-hook-adapter" (
    builtins.replaceStrings [ "@path@" "@home@" ] [ runtimePath home ]
      (builtins.readFile "${agyDir}/agy-hook-adapter.sh")
  );

  # These run the copies claude.nix deploys to ~/.claude/hooks/.
  # PostToolUse has no channel back to the model, so static-check output is saved there and returned in PostInvocation.
  shell = "run_command";
  write = "write_file|edit_file|write_to_file|replace_file_content|multi_replace_file_content";
  hook = event: name: {
    type = "command";
    command = "${adapter} ${event} ${home}/.claude/hooks/${name}.sh";
    timeout = 30;
  };
  hooksJson = pkgs.writeText "hooks.json" (builtins.toJSON {
    claude-guards = {
      # The dispatcher selects child hooks by the tool_name after adapter conversion (Bash / Write / Edit)
      PreToolUse = [
        {
          matcher = "${shell}|${write}";
          hooks = [{
            type = "command";
            command = "${adapter} PreToolUse ${home}/.claude/hooks/pre-tool-dispatch.sh --skip=route-browser-to-crit --skip=require-skill-read";
            timeout = 40;
          }];
        }
      ];
      PostToolUse = [
        {
          matcher = write;
          hooks = map (hook "PostToolUse") [ "static-check" ];
        }
      ];
      PostInvocation = [
        {
          type = "command";
          command = "${adapter} PostInvocation __flush__";
          timeout = 10;
        }
      ];
    };
  });

  # The deny list of .claude/settings.json in Antigravity CLI syntax.
  # A read_file deny also blocks write_file, so one line covers both for secrets.
  deny = [
    "command(nixos-rebuild)"
    "command(darwin-rebuild)"
    "command(home-manager switch)"
    "command(nh)"
    "command(nix flake update)"
    "read_file(${home}/dotfiles/secrets/)"
    "read_file(${home}/dotfiles/secrets-agents/)"
    "write_file(${home}/dotfiles/flake.lock)"
  ];

  pluginJson = pkgs.writeText "plugin.json" (builtins.toJSON {
    name = "dotfiles";
  });
in
{
  # Bundle rules, skills and hooks into one plugin, so `plugin disable dotfiles` turns it all off.
  # As in claude.nix, copy real files because the Windows side of WSL cannot read Nix store symlink targets.
  home.activation.antigravity-config = lib.hm.dag.entryAfter [ "writeBoundary" "claude-config" ] ''
    dst="$HOME/.gemini/config/plugins/dotfiles"
    chmod -R u+w "$dst" 2>/dev/null || true
    rm -rf "$dst"
    mkdir -p "$dst/rules"
    install -m644 ${pluginJson} "$dst/plugin.json"
    install -m644 ${hooksJson} "$dst/hooks.json"
    cat "${agyDir}/preamble.md" "${guideDir}/common.md" > "$dst/rules/AGENTS.md"
    chmod 644 "$dst/rules/AGENTS.md"
    cp -rL "${claudeSrc}/skills" "$dst/skills"
    chmod -R u+w "$dst/skills"
    if [ -d "${claudeSrc}/agents" ]; then
      cp -rL "${claudeSrc}/agents" "$dst/agents"
      chmod -R u+w "$dst/agents"
    fi

    # settings.json is shared with settings the CLI writes at runtime, so replace only the deny list managed here.
    settings="$HOME/.gemini/antigravity-cli/settings.json"
    mkdir -p "$(dirname "$settings")"
    [ -s "$settings" ] || echo '{}' > "$settings"
    ${pkgs.jq}/bin/jq \
      --argjson deny '${builtins.toJSON deny}' \
      '.permissions.deny = $deny' \
      "$settings" > "$settings.tmp" && install -m644 "$settings.tmp" "$settings"
    rm -f "$settings.tmp"
  '';
}
