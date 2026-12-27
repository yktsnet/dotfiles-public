#!/usr/bin/env bash
# PreToolUse hook (Edit|Write|Bash): deny direct edits to Nix-managed files under the deployed ~/.claude.
# home-manager/modules/claude.nix deploys them with rm -rf + copy, so a direct edit
# under ~/.claude is lost at the next rebuild.
# For Edit|Write it checks file_path; for Bash it checks writes through the shell such as
# redirects / sed -i / tee (reads such as cat / grep / diff pass).
home="${HOME}"
input=$(cat)
tool_name=$(printf '%s' "$input" | jq -r '.tool_name // ""')

guarded="(settings\\.json|CLAUDE\\.md|(hooks|skills|agents)(/|\\b))"
dotfiles_path="the same relative path under .claude/ in this repo (for CLAUDE.md only, the guide under home-manager/config/claude/)"

case "$tool_name" in
  Bash)
    cmd=$(printf '%s' "$input" | jq -r '.tool_input.command // ""')
    target="(~|\\\$HOME|${home})/\\.claude/${guarded}"
    printf '%s' "$cmd" | grep -Eq "$target" || exit 0
    # Redirects that discard output to /dev/null are not writes. Drop them before matching, because
    # the 2>/dev/null on read-only commands would otherwise trigger a false positive.
    cmd=$(printf '%s' "$cmd" | sed -E 's#[0-9]*>>?[[:space:]]*/dev/null##g')
    # A heredoc body is data (documents, commit messages), not commands, so exclude it
    # from matching. The redirect is on the opening line, so `cat <<EOF > deployed-path`
    # is still caught without the body. Keep the body when it is fed to a shell, since it
    # is then the command itself. \047 is ' in octal (awk is wrapped in single quotes).
    cmd=$(printf '%s' "$cmd" | awk '
      delim != "" {
        if ($0 ~ "^[[:space:]]*" delim "[[:space:]]*$") delim = ""
        next
      }
      {
        if (match($0, /<<-?[[:space:]]*[\042\047]?[A-Za-z_][A-Za-z0-9_]*/)) {
          tok = substr($0, RSTART, RLENGTH)
          sub(/^<<-?[[:space:]]*[\042\047]?/, "", tok)
          if ($0 !~ /(^|[[:space:];&|`(])(sudo[[:space:]]+)?(bash|sh|zsh|dash|env)([[:space:]]|$)/) delim = tok
        }
        print
      }')
    # Only match write syntax that is tied to the target. Matching on "there is write
    # syntax somewhere" mistakes the `>` of a `<timestamp>` in the body for a redirect
    # and denies even edits on the source side. Require the target to appear within the
    # same segment (up to the next ; & | ` ) ).
    seg='[^;&|`)]*'
    # In-place editing is limited to -i of sed / perl / ruby. Treating a bare `-i` as a
    # write would block `grep -i`. General interpreters such as python / node mostly run
    # read-only `-c` code, so do not match them by name (a write comes with a redirect).
    inplace="(^|[[:space:];&|\`(])(sed|perl|ruby)[[:space:]]+${seg}-[[:alnum:]]*i([[:space:]]|=)${seg}${target}"
    verbs="(^|[;&|\`(])[[:space:]]*(sudo[[:space:]]+)?(tee|cp|mv|rm|ln|mkdir|touch|chmod|install|dd|truncate|patch)[[:space:]]+${seg}${target}"
    redirect=">>?[[:space:]]*[\"\047]?${target}"
    printf '%s' "$cmd" | grep -Eq "(${redirect}|${inplace}|${verbs})" || exit 0
    ;;
  *)
    file_path=$(printf '%s' "$input" | jq -r '.tool_input.file_path // ""')
    # Strip the deployed prefix and map to the relative path on the source side.
    case "$file_path" in
      "$home/.claude/"*) rel="${file_path#"$home/.claude/"}" ;;
      *) exit 0 ;;
    esac
    case "$rel" in
      CLAUDE.md)
        dotfiles_path="the guide under home-manager/config/claude/ in this repo"
        ;;
      settings.json|hooks/*|skills/*|agents/*)
        dotfiles_path=".claude/$rel in this repo"
        ;;
      *) exit 0 ;;
    esac
    ;;
esac

cat <<EOF
{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":"settings.json, CLAUDE.md, hooks/, skills/ and agents/ under the deployed ~/.claude are managed by Nix: home-manager (home-manager/modules/claude.nix) replaces them with rm -rf and a copy. Do not change them directly, with Edit/Write or through the shell; the next home-manager switch / rebuild discards the change. Edit ${dotfiles_path} instead and leave the deployment to the user. Reading is not restricted."}}
EOF
