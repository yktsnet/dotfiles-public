# publish: make it Public

Private → Public is **the only irreversible point, which cannot be undone after publishing** (history can remain in forks, crawls, and archives). Do not publish with a single gh command; always go through this procedure.

## Premises

- The scaffold stage is done (LICENSE, README core message, CI; dependabot too for shared repos). If not, do that first.
- Fleshing out the README (readme stage) and the English version (i18n stage) are by default done before publishing. They may be omitted only when the user explicitly is in a hurry.

## 1. Full-history secret scan (before publishing, mandatory)

Look at **the whole git history**, not just the working tree.

```bash
# generic scan (gitleaks)
nix run nixpkgs#gitleaks -- detect --source . --log-opts="--all"
```

```bash
# fleet-specific value scan: check that real values from the secrets-agents dictionary are not in history
# grep the whole history for the values in the "実値" column of ~/dotfiles/secrets-agents/*.md
# (domains, Tailscale IPs, Tunnel UUIDs, OAuth Secrets, SSH users, etc.)
git grep -I "{real value}" $(git rev-list --all) | head
```

The dictionary has many real values, so you may narrow to those that could relate to the repo (deploy targets, services used). But always check the full history for `<BASE_DOMAIN>`, Tailscale IPs, and OAuth/tskey values.

**If something is detected**: stop publishing and report to the user. Rewriting history (`git filter-repo`) has large effects, so the advisor (相談者) does not do it on their own.

## 2. Last-minute check

```
[ ] Scan result clean (gitleaks + dictionary grep)
[ ] LICENSE year and owner are correct
[ ] README images and GIFs reference in-repo paths (no external URLs or private dependencies)
[ ] .env is not tracked (git ls-files | grep -c '\.env$' is 0)
[ ] Values registered in GitHub Secrets are not written directly in workflow YAML
```

## 3. Publish

Present the scan result to the user and **confirm once at this point** whether it is OK to publish (because it is irreversible; may be omitted if "do everything through publishing at once" was stated explicitly beforehand).

```bash
gh repo edit {owner}/{repo} --visibility public --accept-visibility-change-consequences
```

## 4. Settings right after publishing (those that could not be set on private/Free)

Do this only for repos with the dependabot auto-merge workflow. Skip if not added.

```bash
# enable auto-merge (premise of the dependabot-auto-merge workflow)
gh repo edit {owner}/{repo} --enable-auto-merge

# ruleset on main: CI job name in required status checks, Repository admin in bypass
gh api repos/{owner}/{repo}/rulesets -X POST --input - <<'EOF'
{
  "name": "main-protection",
  "target": "branch",
  "enforcement": "active",
  "conditions": { "ref_name": { "include": ["~DEFAULT_BRANCH"], "exclude": [] } },
  "rules": [
    { "type": "required_status_checks",
      "parameters": { "strict_required_status_checks_policy": false,
        "required_status_checks": [ { "context": "test" } ] } }
  ],
  "bypass_actors": [
    { "actor_id": 5, "actor_type": "RepositoryRole", "bypass_mode": "always" }
  ]
}
EOF
```

Match `"context": "test"` to the CI job name (`jobs.{name}` in `ci.yml`). `actor_id: 5` is Repository admin.

## 5. Checks after publishing

```
[ ] The repo page is visible anonymously (gh api repos/{owner}/{repo} --jq .private is false)
[ ] The README's CI badge and GIF render
[ ] If §4 was done, the ruleset is active (gh api repos/{owner}/{repo}/rulesets --jq '.[].name') and allow_auto_merge is true
```

## 6. Relocate locally (~/github-private → ~/github-public)

The local convention is "match visibility and directory". Once publishing is confirmed, **move the working copy as is without asking for confirmation** (the user's confirmation was settled by the publishing decision in §3. mv is reversible, and stopping here leads to the relocation being missed. It is part of this stage's definition of done).

```bash
mv ~/github-private/{repo} ~/github-public/{repo}
```

git itself is unaffected (the repo is self-contained and the remote URL does not depend on the path). What needs to be made consistent is **the surroundings that reference the old path absolutely**; check the following.

```bash
# absolute path references from other repos and settings (PYTHONPATH, scripts, launchd, cron, etc.)
grep -rn "github-private/{repo}" ~/dotfiles ~/github-private ~/github-public 2>/dev/null
```

- venvs (including `pip install -e` ones) record the old path, so recreate them after moving
- Open editors and running Claude sessions are looking at the old path, so tell the user it was moved
