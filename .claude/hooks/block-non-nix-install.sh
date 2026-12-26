#!/usr/bin/env bash
# PreToolUse hook (Bash): deny installs through package managers outside Nix.
# Unlike prefix-based deny rules, this also catches execution by path (/tmp/venv/bin/pip etc.)
# and installs inside compound commands. Text inside quotes (commit messages etc.) is removed
# before matching, and only command positions (line start, or after ; | & ` $( ) match.
cmd=$(jq -r '.tool_input.command // ""')
stripped=$(printf '%s' "$cmd" | sed "s/'[^']*'//g" | sed 's/"[^"]*"//g')

pre='(^|[;&|`]|\$\()[[:space:]]*(sudo[[:space:]]+)?(env[[:space:]]+)?([[:alnum:]@/_.~+-]*/)?'
mgr='(pip3?[[:space:]]+install|pipx[[:space:]]+install|python3?[[:space:]]+-m[[:space:]]+pip[[:space:]]+install|uv[[:space:]]+pip[[:space:]]+install|brew[[:space:]]+(install|reinstall|upgrade|tap)|cargo[[:space:]]+install|gem[[:space:]]+install|yarn[[:space:]]+global[[:space:]]+add|(npm|pnpm)[[:space:]]+(install|i|add)[^;|&]*[[:space:]](-g|--global)([[:space:]]|$))'

if printf '%s' "$stripped" | grep -Eq "$pre$mgr"; then
  cat <<'EOF'
{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":"Every device in this fleet is managed by Nix. Direct installs with pip / brew / npm -g / cargo / gem are not allowed, not even inside a venv. Read the nix-tool-install skill and use nix run / nix shell / home.nix / the repo's shell.nix as appropriate. For a temporary Python dependency, use for example: nix-shell -p \"python3.withPackages (ps: [ ps.pyyaml ps.fastapi ])\" --run '...'"}}
EOF
fi
exit 0
