#!/usr/bin/env bash
# PreToolUse hook (Edit|Write|Bash): deny direct edits to Nix-managed files under the deployed config dirs.
# The deployed dirs are ~/.claude (Claude Code) and ~/.gemini/config/plugins/dotfiles (Antigravity).
# home-manager/modules/{claude,antigravity}.nix deploys them with rm -rf + copy, so a direct edit
# to a deployed file is lost at the next rebuild.
# For Edit|Write it checks file_path; for Bash it checks writes through the shell such as
# redirects / sed -i / tee, found by lib/shell_segments.py (reads such as cat / grep / diff pass).
home="${HOME}"
input=$(cat)
# Most calls stop here without starting another process
case "$input" in *settings.json* | *CLAUDE.md* | *hooks* | *skills* | *agents* | *plugins*) ;; *) exit 0 ;; esac
tool_name=$(printf '%s' "$input" | jq -r '.tool_name // ""')

guarded="(settings\\.json|CLAUDE\\.md|(hooks|skills|agents)(/|\\b))"
dotfiles_path="the same relative path under .claude/ in this repo (for CLAUDE.md, home-manager/config/claude/common.md; for the Antigravity plugin, home-manager/modules/antigravity.nix and home-manager/config/antigravity/)"

case "$tool_name" in
  Bash)
    target="(~|\\\$HOME|${home})/(\\.claude/${guarded}|\\.gemini/config/plugins/dotfiles(/|\\b))"
    # Only paths that are written to count, so a deployed path in a read, a quoted text or a heredoc
    # body passes. General interpreters such as python / node are mostly run with read-only `-c`,
    # so they are not caught by command name (a write comes with a redirect).
    writes=$(printf '%s' "$input" | python3 "${0%/*}/lib/shell_segments.py" --writes) || exit 1
    printf '%s\n' "$writes" | grep -Eq "^${target}" || exit 0
    ;;
  *)
    file_path=$(printf '%s' "$input" | jq -r '.tool_input.file_path // ""')
    # Strip the deployed config dir and map to the relative path on the source side.
    case "$file_path" in
      "$home/.claude/"*)
        rel="${file_path#"$home/.claude/"}"
        case "$rel" in
          CLAUDE.md)
            dotfiles_path="home-manager/config/claude/common.md in this repo"
            ;;
          settings.json|hooks/*|skills/*|agents/*)
            dotfiles_path=".claude/$rel in this repo"
            ;;
          *) exit 0 ;;
        esac
        ;;
      "$home/.gemini/config/plugins/dotfiles/"*)
        rel="${file_path#"$home/.gemini/config/plugins/dotfiles/"}"
        case "$rel" in
          rules/AGENTS.md)
            dotfiles_path="home-manager/config/antigravity/preamble.md and home-manager/config/claude/common.md in this repo"
            ;;
          skills/*|agents/*)
            dotfiles_path=".claude/$rel in this repo"
            ;;
          *)
            dotfiles_path="home-manager/modules/antigravity.nix and home-manager/config/antigravity/ in this repo"
            ;;
        esac
        ;;
      *) exit 0 ;;
    esac
    ;;
esac

jq -nc --arg p "$dotfiles_path" '{
  hookSpecificOutput: {
    hookEventName: "PreToolUse",
    permissionDecision: "deny",
    permissionDecisionReason: ("The deployed config dirs (~/.claude, ~/.gemini/config/plugins/dotfiles) are managed by Nix: home-manager/modules/{claude,antigravity}.nix replaces them with rm -rf and a copy. Do not change them directly, with Edit/Write or through the shell; the next rebuild discards the change. Edit " + $p + " instead and leave the deployment to the user. Reading is not restricted.")
  }
}'
