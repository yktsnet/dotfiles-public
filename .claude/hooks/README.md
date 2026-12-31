# hooks

`deny` in `settings.json` matches only string prefixes. Even with `Bash(pip install *)` in place, `/tmp/venv/bin/pip install x` or `make setup && pip install x` does not match. **When you want to prohibit an action rather than a string**, use a hook to decide.

Each hook file's header comment is the source of truth for what it blocks; there is no summary table. Hooks are registered (matcher and timeout) in `../settings.json`. The `PreToolUse` hooks for `Edit|Write|Bash` are the exception: `pre-tool-dispatch.sh` keeps a list of hooks per tool and runs them in parallel, so when you add or remove one, update that list rather than `settings.json`. `home-manager/modules/claude.nix` deploys them to `~/.claude`, and `home-manager/modules/antigravity.nix` runs the same guards through `agy-hook-adapter.sh`.

## How to write a hook

**Read stdin with `cat`.** With `input=$(</dev/stdin)`, Linux cannot open `/dev/stdin` when stdin is a socket, so the input is empty and everything passes. Use `input=$(cat)`.

**Match commands, not text.** Do not parse the shell command in the hook. `lib/shell_segments.py` lists the simple commands in it, without quotes, comments, heredoc bodies and prefixes such as `sudo` or `FOO=1`, and including those inside subshells, `$(...)`, `bash -c` and heredocs fed to a shell. Text that is not valid shell is split without regard to quotes, so a guard errs towards blocking.

| Need | Use | Example |
|---|---|---|
| Match a command by regex | `python3 lib/shell_segments.py`: one command per line, words separated by tabs | `block-non-nix-install.sh` |
| Check which paths are written | the same with `--writes`: one path per line | `block-live-claude-config-edit.sh` |
| Know the directory a command runs in (`cd`, `git -C`) | import `parse` and `git_call` | `no-branch-in-checkout.sh` |

**Exit non-zero when the check itself fails.** `pre-tool-dispatch.sh` blocks the call when a child is missing or exits with anything but 0 or 2, so a pass must be exit 0. A pipeline or `|| exit 0` hides the status of the parser; take its output first: `commands=$(... lib/shell_segments.py) || exit 1`.

**Exit early.** Every Bash call runs all of these hooks. Before starting Python or `jq`, use a shell `case` on the raw input to pass commands that lack every word the hook looks for.

**Write the rejection message to route the agent.** A rejected agent tries another way, and the rejection text decides which. Put both the reason and the alternative procedure in `permissionDecisionReason`. If all you need is a wall, `deny` is enough. The advantage of a hook is that it can steer the agent to the right path as it rejects (`block-live-claude-config-edit.sh` rewrites the edit target to the canonical path and returns it).

Put regression tests in `tests/`. Feed real payloads through the hook, and confirm that what should be blocked is blocked and that reads are not caught by mistake.
