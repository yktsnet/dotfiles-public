{ pkgs, inputs, ... }:

let
  critPkg = inputs.crit.packages.${pkgs.stdenv.hostPlatform.system}.default;

  # Put the crit live review UI over a running local page: one entry point for both agent and
  # user. A bin, because non-interactive shells such as the agent's Bash do not load zsh functions.
  critLive = pkgs.writeShellScriptBin "crit-live" ''
    set -euo pipefail

    url=''${1:-}
    if [ -z "$url" ]; then
      echo "usage: crit-live <http://localhost:PORT[/path]>" >&2
      exit 2
    fi
    case "$url" in
      http://localhost:* | http://127.0.0.1:* | https://localhost:* | https://127.0.0.1:*) ;;
      *)
        echo "crit-live: only loopback URLs are accepted (got: $url)" >&2
        exit 2
        ;;
    esac

    # With a daemon already running in this directory, crit live hangs silently
    # (no listener, no log). Exit early and say why.
    if ${critPkg}/bin/crit status 2>/dev/null | grep -Eq '^Daemon:[[:space:]]+running'; then
      echo "crit-live: a review is already running in this directory. Press Finish Review or close it with d stop first." >&2
      exit 1
    fi

    exec ${critPkg}/bin/crit live "$url"
  '';
in
{
  home.packages = [
    critPkg
    critLive
  ];

  # Installed via the marketplace plugin, not crit's bundled `crit install claude-code`.
  # crit only detects the latter, so suppress the "not installed" notice it shows on every launch
  home.sessionVariables.CRIT_NO_INTEGRATION_CHECK = "1";
}
