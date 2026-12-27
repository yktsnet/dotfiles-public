# hooks

`deny` in `settings.json` matches only string prefixes. Even with `Bash(pip install *)` in place, `/tmp/venv/bin/pip install x` or `make setup && pip install x` does not match. **When you want to prohibit an action rather than a string**, use a hook to decide.

Each hook file's header comment is the source of truth for what it blocks; there is no summary table. Hooks are registered (matcher and timeout) in `../settings.json`. `home-manager/modules/claude.nix` deploys them to `~/.claude`.

## How to write a hook

**Read stdin with `cat`.** With `input=$(</dev/stdin)`, Linux cannot open `/dev/stdin` when stdin is a socket, so the input is empty and everything passes. Use `input=$(cat)`.

**Match at command position.** Drop quoted contents first (so that merely writing `pip install` in a commit message does not fire), and match only at the start of a line or right after `;` `|` `&` `` ` `` `$(`. Also handle path-qualified commands and `sudo` / `env` prefixes. `block-non-nix-install.sh` is a working example.

**Write the rejection message to route the agent.** A rejected agent tries another way, and the rejection text decides which. Put both the reason and the alternative procedure in `permissionDecisionReason`. If all you need is a wall, `deny` is enough. The advantage of a hook is that it can steer the agent to the right path as it rejects (`block-live-claude-config-edit.sh` rewrites the edit target to the canonical path and returns it).

Put regression tests in `tests/`. Feed real payloads through the hook, and confirm that what should be blocked is blocked and that reads are not caught by mistake.
