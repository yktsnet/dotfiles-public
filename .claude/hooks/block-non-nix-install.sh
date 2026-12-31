#!/usr/bin/env bash
# PreToolUse hook (Bash): deny installs with package managers outside Nix.
# Unlike prefix-style deny rules, it also catches runs by path (/tmp/venv/bin/pip etc.) and installs
# inside compound commands. lib/shell_segments.py lists the commands, so quoted text and heredoc
# bodies (commit messages etc.) are not matched.
input=$(cat)
# Most commands stop here without starting another process
case "$input" in *install* | *brew* | *global* | *npm*) ;; *) exit 0 ;; esac
commands=$(printf '%s' "$input" | python3 "${0%/*}/lib/shell_segments.py") || exit 1

# `uv add` / `npm install` (without -g) declare a repo dependency, not an install into the environment, so they are excluded.
mgr='(pip3?[[:space:]]+install|pipx[[:space:]]+install|python3?[[:space:]]+-m[[:space:]]+pip[[:space:]]+install|uv[[:space:]]+(pip[[:space:]]+install|tool[[:space:]]+install)|brew[[:space:]]+(install|reinstall|upgrade|tap)|cargo[[:space:]]+install|gem[[:space:]]+install|go[[:space:]]+install|yarn[[:space:]]+global[[:space:]]+add|(npm|pnpm)[[:space:]]+(install|i|add).*[[:space:]](-g|--global)([[:space:]]|$))'

if printf '%s\n' "$commands" | grep -Eq "^$mgr"; then
  cat <<'EOF'
{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":"Every device in this fleet is managed by Nix. Direct installs with pip / brew / npm -g / cargo / gem are not allowed, not even inside a venv. Read the nix-tool-install skill and use nix run / nix shell / home.nix / the repo's shell.nix as appropriate. For a temporary Python dependency, use for example: nix-shell -p \"python3.withPackages (ps: [ ps.pyyaml ps.fastapi ])\" --run '...'"}}
EOF
fi
exit 0
