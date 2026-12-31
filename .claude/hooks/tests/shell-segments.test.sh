#!/usr/bin/env bash
# Check the commands, directories and written paths that lib/shell_segments.py finds.
#
#   bash .claude/hooks/tests/shell-segments.test.sh
lib="$(cd "$(dirname "$0")/../lib" && pwd)"
HOME=/h python3 - "$lib" <<'PY'
import sys

sys.dont_write_bytecode = True
sys.path.insert(0, sys.argv[1])
from shell_segments import parse, written_paths

fails = 0


def check(command, *want):
    global fails
    got = [f"{s.dir}: {' '.join(s.words)}" for s in parse(command, "/w") if s.words]
    if got != list(want):
        fails += 1
        print(f"FAIL {command!r}\n  want {list(want)}\n  got  {got}")


def writes(command, *want):
    global fails
    got = [p for s in parse(command, "/w") for p in written_paths(s)]
    if got != list(want):
        fails += 1
        print(f"FAIL writes {command!r}\n  want {list(want)}\n  got  {got}")


# Directories
check("cd a && x; cd .. && y", "/w: cd a", "/w/a: x", "/w/a: cd ..", "/w: y")
check("(cd a; x) && y", "/w: cd a", "/w/a: x", "/w: y")
check("{ cd a; x; }; y", "/w: cd a", "/w/a: x", "/w/a: y")
check("cd ~/a; cd \"$HOME/b c\"; x", "/w: cd /h/a", "/h/a: cd /h/b c", "/h/b c: x")
check("cd a; cd -; x", "/w: cd a", "/w/a: cd -", "/w: x")
check("cd a | x; y", "/w: cd a", "/w: x", "/w: y")
check("bash -c 'cd a; x'; y", "/w: bash -c cd a; x", "/w: cd a", "/w/a: x", "/w: y")
check("cd $X; y", "/w: cd $X", "/w: y")

# What counts as a command
check("echo 'a; b' \"c && d\" # e; f", "/w: echo a; b c && d")
check("echo a#b; c", "/w: echo a#b", "/w: c")
check("A=1 sudo -u me env B=2 /bin/x y", "/w: /bin/x y")
check("timeout 5 x; xargs -n 1 y", "/w: x", "/w: y")
check("caffeinate -i x; caffeinate -dit 60 -w 1 y; caffeinate", "/w: x", "/w: y", "/w: caffeinate")
check("sudo -nu me x; sudo -uroot y z", "/w: x", "/w: y z")
check("x 2>&1 >/dev/null | y &> z", "/w: x", "/w: y")
check("for f in a b; do x $f; done", "/w: for f in a b", "/w: x $f")
check("x `y \\`z\\``", "/w: z", "/w: y `z`", "/w: x `y \\`z\\``")
check("x <(y) $((1 << 2)) $(z)", "/w: y", "/w: z", "/w: x <(y) $((1 << 2)) $(z)")
check("a \\\n  b\nc", "/w: a b", "/w: c")
check("x \"$(y \"a b\")\"", "/w: y a b", "/w: x $(y \"a b\")")

# Heredocs
check("a <<'E' && b\n$(c)\nE\nd", "/w: a", "/w: b", "/w: d")
check("a <<E\n$(c) d\nE", "/w: a", "/w: c")
check("a <<-E <<F\n\tb\n\tE\nc\nF\nd", "/w: a", "/w: d")
check("bash -s <<E\nx\nE", "/w: bash -s", "/w: x")
check("bash x.sh <<E\ny\nE", "/w: bash x.sh")
check("cat <<E | sudo sh\nx\nE", "/w: cat", "/w: sh", "/w: x")
check("cat <<E |\nx\nE\nsh", "/w: cat", "/w: sh", "/w: x")
check("bash <<< 'x y'", "/w: bash", "/w: x y")
check(
    "eval \"$(cat <<'E'\nx\nE\n)\"",
    "/w: cat",
    "/w: eval $(cat <<'E'\nx\nE\n)",
    "/w: cat",
    "/w: x",
    "/w: $(cat <<'E'\nx\nE\n)",
)
check("a <<E\nx", "/w: a", "/w: x")

# Broken input lists too much, not too little
check('a "b\nc', "/w: a b", "/w: c")
check("a $(b", "/w: b", "/w: a $(b")

# Written paths
writes("a > x 2>> y >/dev/null 2>&1", "/w/x", "/w/y")
writes("cp a b; mv c d; ln -s e f; install -d g", "/w/b", "/w/c", "/w/d", "/w/f", "/w/g")
writes("dd if=a of=b", "/w/b")
writes("sed -n p a; sed -i.bak -e s/a/b/ c; sed -i '' s/a/b/ d", "/w/c", "/w/d")
writes("cd s && { a; } > x", "/w/s/x")

print(f"{fails} failed" if fails else "all passed")
sys.exit(fails > 0)
PY
