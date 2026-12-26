#!/usr/bin/env bash
# Check that the list of files changed on the branch (committed and staged) matches the Issue's `対象`.
# Silent with exit code 0 if they match. Otherwise print missing and extra paths separately and exit 1.
#
#   check-scope.sh <Issue file>
set -euo pipefail

issue="${1:-}"
if [ -z "$issue" ] || [ ! -f "$issue" ]; then
  echo "usage: check-scope.sh <issue-file>" >&2
  exit 2
fi

# Reading `対象`. Both a comma list on one line and a `- ` bullet list from the next line are accepted.
# Parenthesized notes (half- or full-width) are removed first, after normalizing full-width ones to half-width (so it works regardless of locale). This keeps commas inside a note from splitting wrongly.
# `対象外:` does not match `対象:` at line start, so it does not get mixed in.
declared=$(awk '
  BEGIN { inblock = 0 }
  /^対象:/ { inblock = 1; sub(/^対象:/, ""); if ($0 ~ /[^ \t]/) print; next }
  inblock && /^[ \t]*- / { sub(/^[ \t]*- /, ""); print; next }
  inblock { exit }
' "$issue" \
  | sed -E 's/（/(/g; s/）/)/g; s/\([^)]*\)//g' \
  | tr ',' '\n' \
  | sed -E 's/`//g; s/^[[:space:]]+//; s/[[:space:]]+$//' \
  | awk 'NF { print $1 }' \
  | sort -u)

if [ -z "$declared" ]; then
  echo "error: no paths found under '対象' in $issue" >&2
  exit 2
fi

base=$(git merge-base origin/main HEAD)
actual=$(git diff --name-only --cached "$base" | grep -v '^issues/' | sort -u || true)

missing=$(comm -23 <(printf '%s\n' "$declared") <(printf '%s\n' "$actual") | awk 'NF')
extra=$(comm -13 <(printf '%s\n' "$declared") <(printf '%s\n' "$actual") | awk 'NF')

if [ -z "$missing" ] && [ -z "$extra" ]; then
  exit 0
fi

if [ -n "$missing" ]; then
  echo "missing (declared in the issue but not changed):"
  printf '%s\n' "$missing" | sed 's/^/  /'
fi
if [ -n "$extra" ]; then
  echo "extra (changed but not declared in the issue):"
  printf '%s\n' "$extra" | sed 's/^/  /'
fi
exit 1
