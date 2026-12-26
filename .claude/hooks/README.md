# hooks

`deny` in `settings.json` only looks at string prefixes. Even with `Bash(pip install *)` in place, `/tmp/venv/bin/pip install x` or `make setup && pip install x` does not match. **When what you want to prohibit is an action rather than a string**, judge it with a hook.

For what each hook blocks, the header comment of that file is the source of truth. There is no list table. Registration (matcher and timeout) is in `../settings.json`. `home-manager/modules/claude.nix` deploys them to `~/.claude`.

## Patterns for writing them

**Read stdin with `cat`.** With `input=$(</dev/stdin)`, on Linux `/dev/stdin` cannot be opened when stdin is a socket, so it passes through empty. Use `input=$(cat)`.

**Judge by command position.** Drop quoted contents first (so that merely writing `pip install` in a commit message does not fire), and restrict matching to the start of a line or right after `;` `|` `&` `` ` `` `$(`. Also absorb path-qualified execution and `sudo` / `env` prefixes. `block-non-nix-install.sh` is a working example.

**Write the rejection message as a router.** When rejected, the Agent tries another way, and the rejection text decides what it tries. Put both the reason and the alternative procedure in `permissionDecisionReason`. If all you need is a wall, `deny` is enough. The advantage of a hook is that it can steer to the correct path at the moment of rejection (`block-live-claude-config-edit.sh` rewrites the edit target to the canonical path and returns it).

Put regression tests in `tests/`. Actually feed payloads through, and confirm that what should be blocked does not get through and that reads are not falsely caught.
