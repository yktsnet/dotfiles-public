{ config, pkgs, lib, osConfig, ... }:

let
  host = osConfig.networking.hostName;
  # Installed only on hosts where you move between interactive Claude Code sessions
  hasClaudeSessionManager = builtins.elem host [ "macbook" "linux-desktop" ];

  claudeSessionManager = pkgs.tmuxPlugins.mkTmuxPlugin {
    pluginName = "claude-session-manager";
    version = "unstable-2026-07-26";
    src = pkgs.fetchFromGitHub {
      owner = "craftzdog";
      repo = "tmux-claude-session-manager";
      rev = "ac3470e57d143e281dc6822b5d425b295c64412f";
      sha256 = "1jrrpifhydnppzdap0c8m7zhrzvnyrzhf23zhkwk98db9i41fif7";
    };
    rtpFilePath = "claude_session_manager.tmux";

    # `shell` is the state where the turn has ended and only background work remains; it is the user's turn.
    # The plugin treats it as unknown and shows a grey ?, so add a branch handling it like idle.
    postInstall = ''
      substituteInPlace $target/scripts/agents.sh \
        --replace-fail 'else if ($3 == "busy")' 'else if ($3 == "shell")   { icon = "\033[32m●\033[0m idle+sh"; rank = 1 } else if ($3 == "busy")'
    '';
  };

  # Agent display for status-right. Only counts per state, so it stays narrow even with several running in parallel.
  # Which session is waiting is seen in the M-u picker.
  # The three share one background and states differ only by text color. Waiting is bold to stand out.
  # Order is waiting / idle / busy, and zero counts are omitted.
  # Hues follow the M-u picker (the plugin's agents.sh), replaced with Poimandres.
  # The set of sessions also follows M-u. Remote Control sessions have no pane, so agents.sh drops
  # them; counting them here would only leave a count you cannot jump to. They are told apart by the presence of status.
  # `shell` (turn ended, only a background shell remains) counts as idle.
  agentStatus = pkgs.writeShellScript "tmux-agent-status.sh" ''
    set -uo pipefail
    agents="$(claude agents --json 2>/dev/null)" || exit 0
    printf '%s' "$agents" | ${pkgs.jq}/bin/jq -r '
      [ .[] | select(.kind == "interactive" and .status != null) | .status ] as $s
      | def n($st): [$s[] | select(. == $st)] | length;
      [ { n: n("waiting"), style: "fg=#fffac2,bg=#303340,bold" },
        { n: (n("idle") + n("shell")), style: "fg=#5de4c7,bg=#303340" },
        { n: ([$s[] | select(. != "waiting" and . != "idle" and . != "shell")] | length), style: "fg=#d0679d,bg=#303340" } ]
      | [ .[] | select(.n > 0) | "#[\(.style)] ● \(.n) #[default]" ]
      | join(" ")
      | if length > 0 then . + "  " else "" end
    ' 2>/dev/null
  '';
in
{
  programs.tmux = {
    enable = true;

    plugins = lib.optionals hasClaudeSessionManager [
      claudeSessionManager
    ];

    extraConfig = ''
      # When a hidden session started by a popup exits, the default (on) detaches and looks like tmux quit, so turn it off to return to the previous session automatically.
      set -g detach-on-destroy off

      set -g status-right "#(${agentStatus})#(cat ~/.cache/claude/tmux-status.txt 2>/dev/null) "
      set -g status-right-length 120
      set -g status-interval 15
    '' + lib.optionalString hasClaudeSessionManager ''

      # Claude Code session management: launching is unified on c() (the current pane), and M-u handles
      # listing and jumping between running Claudes. Panes not started from a popup are also picked up as loose rows.
      bind-key -n M-u run-shell "PATH=\"${lib.makeBinPath [ pkgs.tmux pkgs.fzf pkgs.jq pkgs.coreutils ]}:\$PATH\" ${claudeSessionManager}/share/tmux-plugins/claude-session-manager/scripts/list.sh '#{q:client_name}'"
    '';
  };
}
