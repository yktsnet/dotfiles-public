#!/usr/bin/env bash
# Collect the guarantee ledgers from yktsnet's public repos and write out a Markdown index.
# Put no timestamp in the output, so weeks with unchanged ledgers produce no diff.
set -euo pipefail

owner=yktsnet
out=${1:-${SHOWCASE_OUT:-docs/guarantees-showcase.md}}

fetch() { gh api -H 'Accept: application/vnd.github.raw' "repos/$owner/$1/contents/$2"; }

# Table data rows: lines starting with `|`, excluding each table's header row and separator row
count_rows() {
  awk '/^[[:space:]]*\|/ { rows++; if ($0 ~ /^[[:space:]]*\|[[:space:]:|-]+\|[[:space:]]*$/ && $0 ~ /-/) seps++ }
       END { print rows - 2 * seps }'
}


repos=$(gh api --paginate "users/$owner/repos?type=owner&per_page=100" \
  --jq '.[] | select(.private | not) | select(.archived | not) | select(.fork | not) | "\(.name) \(.default_branch)"' | sort)

err=$(mktemp)
trap 'rm -f "$err"' EXIT

rows=""
t_repos=0 t_guar=0 t_files=0 latest=
while read -r repo branch; do
  [[ -n "$repo" ]] || continue
  # Treat only 404 as "no ledger". Skipping other failures would commit an index with missing rows
  if ! files=$(gh api "repos/$owner/$repo/contents/docs/guarantees?ref=$branch" --jq '.[] | select(.type == "file") | .name' 2>"$err"); then
    grep -q 'HTTP 404' "$err" && continue
    echo "Failed to list docs/guarantees in $repo:" >&2
    cat "$err" >&2
    exit 1
  fi
  grep -qx 'README.md' <<<"$files" || continue
  echo "Found ledger: $repo" >&2


  guar=0 nfiles=0
  while read -r f; do
    [[ -n "$f" ]] || continue
    [[ "$f" == README.md || "$f" == *.en.md || "$f" != *.md ]] && continue
    n=$(fetch "$repo" "docs/guarantees/$f?ref=$branch" | count_rows)
    guar=$((guar + n)) nfiles=$((nfiles + 1))
  done <<<"$files"

  updated=$(gh api "repos/$owner/$repo/commits?sha=$branch&path=docs/guarantees&per_page=1" --jq '.[0].commit.committer.date[0:10]')

  [[ "$updated" > "$latest" ]] && latest=$updated
  rows+="| [$repo](https://github.com/$owner/$repo/tree/$branch/docs/guarantees) | $guar | $nfiles |"$'\n'
  t_repos=$((t_repos + 1)) t_guar=$((t_guar + guar)) t_files=$((t_files + nfiles))
done <<<"$repos"

# Most guarantees first. Ties are in repo name order
rows=$(printf '%s' "$rows" | sort -t'|' -k3,3nr -k2,2)$'\n'

mkdir -p "$(dirname "$out")"
cat >"$out" <<MD
# 保証台帳の一覧

保証駆動開発（GDD）では、何が壊れてはいけないか（保証）を人が先に承認し、それを固定するテストと実装はエージェントが書く。承認した保証は各リポの保証台帳 \`docs/guarantees/\` に、裏付けるテストと一緒に積み上がる。考え方は [Zenn: 保証駆動開発](https://zenn.dev/yktsnet/articles/202608-guarantee-driven-development) と [README の GDD の段落](../README.md#1-守る約束を先に書く) にある。この一覧は \`.github/scripts/guarantees-showcase.sh\` が週1回書き出すもので、手で直さない。

最終更新: ${latest}

| リポ | 保証 | 対象ファイル |
|---|---:|---:|
${rows}| **合計（${t_repos} リポ）** | **${t_guar}** | **${t_files}** |
MD
echo "Wrote $out" >&2
