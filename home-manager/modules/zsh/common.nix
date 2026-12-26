{ config, ... }:
# Common zsh base (home-manager module).
# OS-independent settings and shell function loading are gathered here, and
# darwin.nix / nixos.nix add the OS-specific differences on top.
{
  programs.zsh = {
    enable = true;
    dotDir = "${config.xdg.configHome}/zsh";

    history = {
      size = 10000;
      save = 10000;
      path = "$HOME/.zsh_history";
      ignoreDups = true;
      share = true;
    };

    sessionVariables = {
      EDITOR = "nvim";
      VISUAL = "nvim";
      PAGER = "less";
    };

    initContent = ''
      unset __HM_ZSH_S_SOURCED

      bindkey -e
      bindkey '^[[A' history-search-backward
      bindkey '^[[B' history-search-forward

      # Load the shell functions of the Issue-driven workflow.
      # The os.sh shims and menu.sh's _pick / _confirm are the base aiagent.sh calls, so load them first.
      ${builtins.readFile ./functions/os.sh}
      ${builtins.readFile ./functions/menu.sh}
      ${builtins.readFile ./functions/aiagent.sh}
    '';
  };
}
