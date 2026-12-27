{ lib, config, ... }:
let
  # The copy source is held as a store path. With a raw path string such as
  # `"${config.home.homeDirectory}/dotfiles"`, the activation script string does not change even
  # when the deployed content does. The home-manager generation stays the same, nixos-rebuild switch
  # does not restart unchanged units, so home-manager-<user>.service does not run and changes never reach ~/.claude.
  # With a store path the content is part of the hash, so the generation changes and it is redeployed.
  claudeSrc = ../../.claude;
  guideDir = ../config/claude;
  guides = [ "common.md" ] ++ config.claude.extraGuides;
  guidePaths = lib.concatMapStringsSep " " (g: ''"${guideDir}/${g}"'') guides;
in
{
  options.claude.extraGuides = lib.mkOption {
    type = lib.types.listOf lib.types.str;
    default = [ ];
    description = ''
      Additional guides appended after common.md (file names under home-manager/config/claude/).
      Keep fleet-specific rules separate so they are not deployed to machines where they mean nothing.
    '';
  };

  # Under `~/.claude` (settings.json / CLAUDE.md / skills / hooks / agents), this repo's
  # `.claude/` and `home-manager/config/claude/` are the source of truth, and an activation
  # script deploys them as real copies. Real copies rather than symlinks because on WSL
  # symlinks into the Nix store cannot be read from the Windows side (\\wsl.localhost\).
  #
  # As a consequence, the `~/.claude` side is generated output. An agent editing
  # `~/.claude/settings.json` etc. directly would lose it at the next switch, so
  # `.claude/hooks/block-live-claude-config-edit.sh` denies the edit and points to
  # the source (this repo's `.claude/`).
  config.home.activation.claude-config = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    dst="$HOME/.claude"
    rm -rf "$dst/settings.json" "$dst/CLAUDE.md" "$dst/skills" "$dst/hooks" "$dst/agents"
    install -Dm644 "${claudeSrc}/settings.json" "$dst/settings.json"
    # The source is kept outside .claude/ because when working on this repo itself the same
    # content would be read twice, as global instructions and as project instructions
    cat ${guidePaths} > "$dst/CLAUDE.md"
    chmod 644 "$dst/CLAUDE.md"
    cp -rL "${claudeSrc}/skills" "$dst/skills"
    cp -rL "${claudeSrc}/hooks" "$dst/hooks"
    chmod -R u+w "$dst/skills" "$dst/hooks"
    # Subagents are optional; sdlc-kit has the ones for the issue workflow
    if [ -d "${claudeSrc}/agents" ]; then
      cp -rL "${claudeSrc}/agents" "$dst/agents"
      chmod -R u+w "$dst/agents"
    fi
    chmod -R u+x "$dst/hooks"
  '';
}
