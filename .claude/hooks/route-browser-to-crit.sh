#!/usr/bin/env bash
# PreToolUse hook (Bash): when a local page is to be shown to the user, route it through crit live.
#
# The only reason to open a loopback URL in a browser is to show it to a human, so deny it and point to crit-live.
# The agent also starts dev servers for its own automated checks, so only advise and let those pass.
# OAuth callbacks are not for showing, so they are out of scope.
cmd=$(jq -r '.tool_input.command // ""')

loopback='https?://(localhost|127\.0\.0\.1)(:[0-9]+)?'
pre='(^|[;&|`]|\$\()[[:space:]]*(sudo[[:space:]]+)?(env[[:space:]]+)?([[:alnum:]@/_.~+-]*/)?'
opener='(wslview|xdg-open|sensible-browser|x-www-browser|open)[[:space:]]'

# Let crit's own launch through (avoid recursing on the path where crit calls the opener)
if printf '%s' "$cmd" | grep -Eq '(^|[[:space:]])(crit-live|crit[[:space:]]+live)([[:space:]]|$)'; then
  exit 0
fi

if printf '%s' "$cmd" | grep -Eq "$pre$opener" \
  && printf '%s' "$cmd" | grep -Eq "$loopback" \
  && ! printf '%s' "$cmd" | grep -Eqi "$loopback[^[:space:]\"']*/(callback|oauth|auth|login)"; then
  cat <<'JSON'
{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":"To show a local page to the user, use `crit-live <url>` instead of opening a browser directly. It adds the crit review UI, so the user can point at elements on the page and collect comments. crit-live blocks until Finish Review, so wait for it and read the comments with `crit comments --json`. Note that if the page has no </body>, pin mode does not open and the user cannot comment. Only when the user explicitly says crit is not needed, give them the URL without opening a browser."}}
JSON
  exit 0
fi

server='((npm|pnpm|yarn|bun)[[:space:]]+(run[[:space:]]+)?(dev|start|serve|preview)|vite([[:space:]]|$)|(next|nuxt|astro|remix)[[:space:]]+dev|ng[[:space:]]+serve|python3?[[:space:]]+-m[[:space:]]+http\.server|php[[:space:]]+-S|(hugo|mkdocs)[[:space:]]+serve[r]?|jekyll[[:space:]]+serve|http-server([[:space:]]|$))'

# Launches via npx / bunx / dlx also count as command positions
runner='((npx|bunx)[[:space:]]+(-y[[:space:]]+)?|(pnpm|yarn)[[:space:]]+dlx[[:space:]]+)?'

if printf '%s' "$cmd" | grep -Eq "$pre$runner$server"; then
  cat <<'JSON'
{"hookSpecificOutput":{"hookEventName":"PreToolUse","additionalContext":"If you want the user to check this server's pages visually, do not just give them the URL; go through `crit-live <url>` (they can point at elements on the page and collect comments). If it is for your own automated checks (curl etc.), nothing needs to be done."}}
JSON
fi
exit 0
