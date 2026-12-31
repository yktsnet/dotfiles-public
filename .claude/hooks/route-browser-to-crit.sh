#!/usr/bin/env bash
# PreToolUse hook (Bash): route browser launches for local pages to crit-live, and remind about it when
# starting a dev server.
# The only reason to open a loopback URL in a browser is to show it to a human, so deny it and point to crit-live.
# The agent also starts dev servers for its own automated checks, so only advise and let those pass.
# OAuth callbacks are not for showing, so they are out of scope.
input=$(cat)
# Most commands stop here without starting another process
case "$input" in
  *localhost* | *127.0.0.1*) ;;
  *npm* | *yarn* | *bun* | *vite* | *" dev"* | *serve* | *php*) ;;
  *) exit 0 ;;
esac
# One command per line, words separated by tabs
commands=$(printf '%s' "$input" | python3 "${0%/*}/lib/shell_segments.py") || exit 1

loopback='https?://(([[:alnum:]-]+\.)*localhost|127\.0\.0\.1)(:[0-9]+)?'
opener='(wslview|xdg-open|sensible-browser|x-www-browser|open)[[:space:]]'

# Let crit's own launch through (avoid recursing on the path where crit calls the opener)
if printf '%s\n' "$commands" | grep -Eq '(^|[[:space:]])(crit-live|crit[[:space:]]+live)([[:space:]]|$)'; then
  exit 0
fi

if printf '%s\n' "$commands" | grep -E "^$opener" | grep -E "$loopback" \
  | grep -Eqvi "${loopback}[^[:space:]\"']*/(callback|oauth|auth|login)"; then
  cat <<'JSON'
{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":"To show a local page to the user, use `crit-live <url>` instead of opening a browser directly. It adds the crit review UI, so the user can point at elements on the page and collect comments. crit-live blocks until Finish Review, so wait for it and read the comments with `crit comments --json`. If the page has no </body>, pin mode does not open and the user cannot comment. Only when the user explicitly says crit is not needed, give them the URL without opening a browser."}}
JSON
  exit 0
fi

server='((npm|pnpm|yarn|bun)[[:space:]]+(run[[:space:]]+)?(dev|start|serve|preview)|vite([[:space:]]|$)|(next|nuxt|astro|remix)[[:space:]]+dev|ng[[:space:]]+serve|python3?[[:space:]]+-m[[:space:]]+http\.server|php[[:space:]]+-S|(hugo|mkdocs)[[:space:]]+serve[r]?|jekyll[[:space:]]+serve|http-server([[:space:]]|$))'

# Launches via npx / bunx / dlx also count as command positions
runner='((npx|bunx)[[:space:]]+(-y[[:space:]]+)?|(pnpm|yarn)[[:space:]]+dlx[[:space:]]+)?'

if printf '%s\n' "$commands" | grep -Eq "^$runner$server"; then
  cat <<'JSON'
{"hookSpecificOutput":{"hookEventName":"PreToolUse","additionalContext":"If you are starting this server to show a page to the user for visual or usability feedback, run `crit-live <url>` instead of giving them the bare URL or opening a browser directly. For automated checks only, proceed as is."}}
JSON
fi
exit 0
