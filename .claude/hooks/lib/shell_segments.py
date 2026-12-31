"""Split a shell command line into its simple commands, for the PreToolUse hooks.

Import `parse(command, cwd)` for Segment objects, or run this file with the hook input on stdin:

  (no option)  one line per command, words separated by tabs, the command name without its path
  --writes     one line per path that a command writes to

Quotes are removed, `sudo` / `env` / `FOO=1` style prefixes are dropped, and commands inside
subshells, $(...), backticks, `bash -c` and heredocs fed to a shell are listed too.

The parser only ever errs towards listing too much. Text that is not valid shell is split without
regard to quotes, so a guard still sees the command names in it.
"""

import json
import os
import re
import sys

ASSIGN = re.compile(r"[A-Za-z_]\w*\+?=")
KEYWORDS = {
    "{",
    "}",
    "!",
    "if",
    "then",
    "else",
    "elif",
    "fi",
    "while",
    "until",
    "do",
    "done",
    "esac",
}
# Commands that run the rest of their arguments, with their options that take a separate value
WRAPPERS = {
    "sudo": "-u -g -h -p -C -r -t -T -U -D -R".split(),
    "env": "-u -C -S --unset --chdir".split(),
    "command": [],
    "builtin": [],
    "exec": ["-a"],
    "time": ["-f", "-o"],
    "nohup": [],
    "caffeinate": ["-t", "-w"],
    "nice": ["-n"],
    "timeout": ["-s", "-k", "--signal", "--kill-after"],
    "xargs": "-I -n -P -L -s -d -E -a".split(),
}
SHELLS = {"bash", "sh", "zsh", "dash", "ksh"}
REDIRECT = re.compile(r"&>>|&>|<<<|<<-|<<|<>|<&|>>|>\||>&|<|>")
PLAIN = re.compile(r"[^\s;&|()<>\\'\"$`*?\[~]+")
ANSI_C = re.compile(r"\$'((?:\\.|[^'\\])*)'", re.S)


class Word(str):
    """A word without its quotes. `dynamic` is the offset where the first part starts whose value
    is not known here (an unknown variable, a substitution, a glob), or -1."""

    dynamic = -1


def make_word(text, dynamic=-1):
    word = Word(text)
    word.dynamic = dynamic
    return word


class Where:
    """The current directory. `certain` is False after a cd whose target could not be read."""

    def __init__(self, dir, certain=True, variables=None):
        self.dir = dir
        self.certain = certain
        self.previous = dir
        self.stack = []
        self.variables = dict(variables or {})

    def copy(self):
        other = Where(self.dir, self.certain, self.variables)
        other.previous = self.previous
        other.stack = list(self.stack)
        return other

    def resolve(self, path):
        certain = self.certain
        dynamic = getattr(path, "dynamic", -1)
        path = str(path)
        if dynamic >= 0:
            path = path[: path.rfind("/", 0, dynamic) + 1]
            if not path:
                return self.dir, False
            certain = False
        path = os.path.expanduser(path)
        if os.path.isabs(path):
            return os.path.normpath(path), dynamic < 0
        return os.path.normpath(os.path.join(self.dir, path)), certain

    def move(self, path):
        self.previous, (self.dir, self.certain) = self.dir, self.resolve(path)


class Segment:
    def __init__(self, words, assigns, writes, where):
        self.words = words
        self.assigns = assigns
        self.writes = writes
        self.where = where
        self.dir = where.dir
        self.certain = where.certain
        self.name = os.path.basename(words[0]) if words else ""
        self.bodies = []
        self.fed_to_shell = False


def takes_value(option, valued):
    """Whether the value of `option` is the next word. In `-uroot` it is attached; in `-nu root` it is not."""
    if option in valued:
        return True
    return (
        bool(re.fullmatch(r"-\w{2,}", option))
        and "-" + option[-1] in valued
        and not any("-" + c in valued for c in option[1:-1])
    )


def strip_prefixes(words):
    """Return (words, assignments) without keywords, assignments and wrapper commands."""
    words, assigns = list(words), []
    while words:
        name = os.path.basename(words[0])
        if words[0] in KEYWORDS:
            words.pop(0)
        elif words[0] == "function" and len(words) > 2:
            del words[:2]
        elif ASSIGN.match(words[0]):
            assigns.append(words.pop(0))
        elif name in WRAPPERS:
            rest = words[1:]
            # `command -v x` only looks x up
            if name == "command" and rest and re.match(r"-p?[vV]", rest[0]):
                break
            while rest and rest[0].startswith("-"):
                option = rest.pop(0)
                if option == "--":
                    break
                if takes_value(option, WRAPPERS[name]) and rest:
                    rest.pop(0)
            if name == "timeout" and rest:
                rest.pop(0)
            if not rest:
                break
            words = rest
        else:
            break
    return words, assigns


def shell_input(words):
    """For a shell invocation, return its -c string, True if it reads commands from stdin, or None."""
    rest = words[1:]
    while rest and rest[0][:1] in ("-", "+") and rest[0] != "-":
        option = rest.pop(0)
        if not option.startswith("--") and "c" in option:
            while rest and rest[0].startswith("-"):
                rest.pop(0)
            return rest[0] if rest else None
        if option in ("-s", "--"):
            return True if option == "-s" or not rest else None
        if option in ("-o", "+o", "-O", "+O", "--rcfile", "--init-file") and rest:
            rest.pop(0)
    return True if not rest or rest[0] in ("-", "/dev/stdin") else None


class Parser:
    def __init__(self, text, where, out, lenient=False, feed=False):
        self.text = text
        self.i = 0
        self.where = where
        self.out = out
        # Set once a quote turns out to be unbalanced: quotes then no longer hide anything
        self.lenient = lenient
        # Treat every heredoc body as commands, because its text ends up in a shell
        self.feed = feed
        self.pipeline = []

    def sub(self, text, where=None, feed=False):
        Parser(
            text, where or self.where.copy(), self.out, self.lenient, feed or self.feed
        ).commands()

    # Commands

    def commands(self, close=None):
        text, n = self.text, len(self.text)
        outer, self.pipeline = self.pipeline, []
        words, writes, bodies, docs = [], [], [], []
        piped = False

        def end(op):
            nonlocal words, writes, bodies, piped
            pipe = op in ("|", "|&")
            segment = None
            if words or writes or bodies:
                segment = self.finish(words, writes, piped or pipe)
                segment.bodies = bodies
                self.pipeline.append(segment)
            for doc in docs:
                if doc[3] is None:
                    doc[3] = segment
            words, writes, bodies = [], [], []
            piped = pipe
            if not pipe:
                self.end_pipeline()

        while self.i < n:
            c = text[self.i]
            if c == close:
                self.i += 1
                break
            if c in " \t\r":
                self.i += 1
            elif c == "#":
                newline = text.find("\n", self.i)
                self.i = n if newline < 0 else newline
            elif c == "\n":
                # A newline right after | continues the pipeline
                if not (piped and not words):
                    end(c)
                self.i += 1
                for doc in docs:
                    self.heredoc(*doc)
                docs = []
            elif c in ";&|" and not text.startswith("&>", self.i):
                op = text[self.i : self.i + 2]
                op = op if op in ("&&", "||", ";;", "|&") else c
                end(op)
                self.i += len(op)
            elif c == "(":
                arithmetic = self.arithmetic_end(self.i) if not words else -1
                if arithmetic > 0:
                    self.substitutions(text[self.i : arithmetic])
                    self.i = arithmetic
                    continue
                end(c)
                self.i += 1
                self.subshell()
            elif c == ")":
                end(c)
                self.i += 1
            elif c in "<>&" and not self.process_substitution():
                op = REDIRECT.match(text, self.i).group()
                self.i += len(op)
                while self.i < n and text[self.i] in " \t":
                    self.i += 1
                start = self.i
                target = self.word()
                if op in ("<<", "<<-"):
                    raw = text[start : self.i]
                    docs.append(
                        [
                            str(target),
                            op == "<<-",
                            bool(re.search(r"[\\'\"]", raw)),
                            None,
                        ]
                    )
                elif op == "<<<":
                    bodies.append(target)
                elif ">" in op and not re.fullmatch(r"\d+-?|-|/dev/null|", target):
                    writes.append(target)
            else:
                start = self.i
                word = self.word()
                if (
                    self.i < n
                    and text[self.i] in "<>"
                    and text[start : self.i].isdigit()
                ):
                    continue
                if word or (text[start] in "'\"" and not self.lenient):
                    words.append(word)
        end("")
        self.pipeline = outer

    def subshell(self):
        saved, self.where = self.where, self.where.copy()
        self.commands(")")
        self.where = saved

    def finish(self, raw, writes, piped):
        where = self.where
        words, assigns = strip_prefixes(raw)
        segment = Segment(words, assigns, writes, where.copy())
        self.out.append(segment)

        declared = assigns if not words else []
        if segment.name in ("export", "declare", "typeset", "local", "readonly"):
            declared = [w for w in words[1:] if ASSIGN.match(w)]
        for word in declared:
            name, value = word.split("=", 1)
            known = word.dynamic < 0 and not name.endswith("+")
            where.variables[name.rstrip("+")] = value if known else None

        if segment.name == "for" and len(words) > 1:
            where.variables[str(words[1])] = None

        if segment.name in ("cd", "pushd", "popd"):
            # In a pipeline each command runs in its own subshell
            self.change_dir(segment, where.copy() if piped else where)
        elif segment.name == "eval":
            self.sub(" ".join(words[1:]), where, self.from_substitution(words[1:]))
        elif segment.name in SHELLS:
            string = shell_input(words)
            if isinstance(string, str):
                self.sub(string, None, self.from_substitution([string]))
        return segment

    @staticmethod
    def from_substitution(words):
        return any(w.startswith(("$(", "`")) for w in words)

    @staticmethod
    def change_dir(segment, where):
        args = [w for w in segment.words[1:] if w == "-" or not w.startswith("-")]
        if segment.name == "popd":
            where.previous = where.dir
            if where.stack:
                where.dir, where.certain = where.stack.pop()
            else:
                where.certain = False
            return
        if segment.name == "pushd":
            where.stack.append((where.dir, where.certain))
        if args and args[0] == "-":
            where.move(where.previous)
        else:
            where.move(args[0] if args else "~")

    def end_pipeline(self):
        """Mark what reaches the stdin of a shell. A body may be read before or after this point."""
        fed = False
        for segment in reversed(self.pipeline):
            reads = segment.name in SHELLS and shell_input(segment.words) is True
            sources = segment.name in ("source", ".") and "/dev/stdin" in segment.words
            fed = fed or reads or sources
            if fed or self.feed:
                segment.fed_to_shell = True
                for body in segment.bodies:
                    self.sub(body, segment.where.copy())
        self.pipeline = []

    def heredoc(self, delimiter, strip_tabs, quoted, segment):
        text, start, at = self.text, self.i, self.i
        while at < len(text):
            stop = text.find("\n", at)
            stop = len(text) if stop < 0 else stop
            line = text[at:stop]
            if (line.lstrip("\t") if strip_tabs else line) == delimiter:
                break
            at = stop + 1
        else:
            # No end line: leave the text in place, so it is read as commands
            return
        self.i = min(stop + 1, len(text))
        body = text[start:at]
        if not quoted:
            self.substitutions(body)
        if segment is None:
            return
        if segment.fed_to_shell or self.feed:
            self.sub(body, segment.where.copy())
        else:
            segment.bodies.append(body)

    # Words

    def word(self):
        """Read one word. Returns an empty word without moving when a separator comes first."""
        text, n = self.text, len(self.text)
        parts, length, dynamic = [], 0, -1

        def add(part, known=True):
            nonlocal length, dynamic
            if not known and dynamic < 0:
                dynamic = length
            parts.append(part)
            length += len(part)

        while self.i < n:
            c = text[self.i]
            plain = PLAIN.match(text, self.i)
            if plain:
                self.i = plain.end()
                add(plain.group())
            elif c in " \t\r\n;&|()<>":
                if parts or not self.process_substitution():
                    break
                start = self.i
                self.i += 2
                self.subshell()
                add(text[start : self.i], False)
            elif c == "\\":
                if text[self.i + 1 : self.i + 2] != "\n":
                    add(text[self.i + 1 : self.i + 2])
                self.i += 2
            elif c == "'":
                stop = -1 if self.lenient else text.find("'", self.i + 1)
                if stop < 0:
                    self.lenient = True
                    self.i += 1
                else:
                    add(text[self.i + 1 : stop])
                    self.i = stop + 1
            elif c == '"':
                self.double_quoted(add)
            elif c in "$`":
                ansi = ANSI_C.match(text, self.i) if not self.lenient else None
                if ansi:
                    codes = {"n": "\n", "t": "\t"}
                    add(
                        re.sub(
                            r"\\(.)",
                            lambda m: codes.get(m[1], m[1]),
                            ansi[1],
                            flags=re.S,
                        )
                    )
                    self.i = ansi.end()
                elif text.startswith('$"', self.i):
                    self.i += 1
                else:
                    self.expansion(add)
            elif c == "~" and re.match(r"~(?=[/\s;&|)]|$)", text[self.i : self.i + 2]):
                self.i += 1
                bare = not parts or ASSIGN.fullmatch("".join(parts))
                add(os.path.expanduser("~") if bare else c)
            else:
                self.i += 1
                add(c, c not in "*?[")
        return make_word("".join(parts), dynamic)

    def double_quoted(self, add):
        text, n = self.text, len(self.text)
        start = self.i
        self.i += 1
        if self.lenient:
            return
        found = []
        while self.i < n:
            c = text[self.i]
            if c == '"':
                self.i += 1
                add("")
                for part, known in found:
                    add(part, known)
                return
            if c == "\\":
                escaped = text[self.i + 1 : self.i + 2]
                if escaped != "\n":
                    found.append(
                        (
                            escaped if escaped and escaped in '"\\$`' else c + escaped,
                            True,
                        )
                    )
                self.i += 2
            elif c in "$`":
                self.expansion(lambda part, known=True: found.append((part, known)))
            else:
                stop = re.compile(r'["\\$`]').search(text, self.i)
                stop = stop.start() if stop else n
                found.append((text[self.i : stop], True))
                self.i = stop
        self.lenient = True
        self.i = start + 1

    def expansion(self, add):
        """Read a $ or ` expansion, and list the commands inside it."""
        text, start = self.text, self.i
        if text[start] == "`":
            closing = re.compile(r"(?:\\.|[^\\`])*`", re.S).match(text, start + 1)
            if not closing:
                self.lenient = True
                self.i += 1
                return
            self.i = closing.end()
            self.sub(re.sub(r"\\([\\`$])", r"\1", closing.group()[:-1]))
            add(text[start : self.i], False)
        elif text.startswith("$(", start):
            arithmetic = self.arithmetic_end(start + 1)
            if arithmetic > 0:
                self.substitutions(text[start + 3 : arithmetic - 2])
                self.i = arithmetic
            else:
                self.i += 2
                self.subshell()
            add(text[start : self.i], False)
        else:
            name = re.compile(r"\$(?:(\w+)|\{(\w+)\})").match(text, start)
            if name:
                self.i = name.end()
                value = self.variable(name[1] or name[2])
                add(name.group() if value is None else value, value is not None)
            elif text.startswith("${", start):
                self.i = self.closing(start + 1, "{", "}")
                self.substitutions(text[start + 2 : self.i])
                add(text[start : self.i], False)
            else:
                self.i += 1
                add("$")

    def variable(self, name):
        if name in self.where.variables:
            return self.where.variables[name]
        if name == "PWD":
            return self.where.dir if self.where.certain else None
        return os.environ.get(name) if name in ("HOME", "USER", "TMPDIR") else None

    def substitutions(self, text):
        """List only the $(...) and backtick commands in text that is otherwise data."""
        scan = Parser(text, self.where.copy(), self.out, self.lenient, self.feed)
        while scan.i < len(text):
            special = re.compile(r"\\.|\$\(|\$\{|`", re.S).search(text, scan.i)
            if not special:
                break
            scan.i = special.start()
            if special.group()[0] == "\\":
                scan.i += 2
            else:
                scan.expansion(lambda part, known=True: None)

    def process_substitution(self):
        return self.text.startswith(("<(", ">("), self.i)

    def closing(self, at, opening, close):
        depth = 0
        for i in range(at, len(self.text)):
            if self.text[i] == opening:
                depth += 1
            elif self.text[i] == close:
                depth -= 1
                if depth == 0:
                    return i + 1
        return len(self.text)

    def arithmetic_end(self, at):
        """The end of the ((...)) that starts at `at`, or -1 if it is something else."""
        if not self.text.startswith("((", at):
            return -1
        end = self.closing(at, "(", ")")
        inner = self.closing(at + 1, "(", ")")
        return end if inner == end - 1 and self.text[inner - 1 : end] == "))" else -1


def crude_split(command, cwd):
    out = []
    for part in re.split(r"[;&|\n()`]", command):
        words, assigns = strip_prefixes(
            [make_word(w) for w in re.sub(r"['\"\\]", "", part).split()]
        )
        writes = [make_word(w) for w in re.findall(r">\s*([^\s>]+)", part)]
        if words or writes:
            out.append(Segment(words, assigns, writes, Where(cwd, False)))
    return out


def parse(command, cwd):
    """List the simple commands of `command` in the order they appear."""
    out = []
    try:
        Parser(command, Where(cwd), out).commands()
    except Exception:
        # A guard must still get something to judge
        return out + crude_split(command, cwd)
    return [s for s in out if s.words or s.writes]


def git_call(segment):
    """For a git command, return (where it runs, subcommand, arguments), else None."""
    if segment.name != "git":
        return None
    where, rest = segment.where.copy(), segment.words[1:]
    while rest and rest[0].startswith("-"):
        option = rest.pop(0)
        name, _, value = option.partition("=")
        if name in ("--git-dir", "--work-tree") and value:
            where.move(make_word(value, max(-1, option.dynamic - len(name) - 1)))
        elif option in ("-C", "--git-dir", "--work-tree") and rest:
            where.move(rest.pop(0))
        elif option in ("-c", "--namespace", "--exec-path", "--config-env") and rest:
            rest.pop(0)
    return (where, rest[0], rest[1:]) if rest else None


def operands(words, valued=()):
    """Return (arguments that are not options, {option: value})."""
    found, options, rest = [], {}, list(words)
    while rest:
        word = rest.pop(0)
        if word == "--":
            return found + rest, options
        if word in valued and rest:
            options[word] = rest.pop(0)
        elif word.startswith("--") and "=" in word:
            name, value = word.split("=", 1)
            options[name] = value
        elif word.startswith("-") and word != "-":
            options[word] = ""
        else:
            found.append(word)
    return found, options


def written_paths(segment):
    """The paths a command writes to, by redirect or by argument. Reads are left out."""
    paths = list(segment.writes)
    name, args = segment.name, segment.words[1:]
    if name in ("cp", "install", "ln"):
        found, options = operands(
            args, ("-t", "--target-directory", "-m", "-o", "-g", "-S")
        )
        target = options.get("-t") or options.get("--target-directory")
        if target:
            paths.append(target)
        elif name == "install" and any(
            re.match(r"-[A-Za-z]*d", o) or o == "--directory" for o in options
        ):
            paths += found
        elif len(found) > 1:
            paths.append(found[-1])
    elif name in ("tee", "mv", "rm", "mkdir", "touch", "chmod", "truncate", "patch"):
        found, options = operands(args)
        paths += found + [v for v in options.values() if v]
    elif name == "dd":
        paths += [a[3:] for a in args if a.startswith("of=")]
    elif name in ("sed", "perl", "ruby") and any(
        re.match(r"-[0-9A-Za-z]*i([^A-Za-z]|e?$)|--in-place", a) for a in args
    ):
        scripts = [
            a
            for a in args
            if re.fullmatch(r"-[0-9A-Za-z]*[ef]", a) and not a.startswith("-i")
        ]
        found, options = operands([a for a in args if a], scripts)
        paths += found if scripts or "--expression" in options else found[1:]
    resolved = []
    for path in paths:
        path = str(path)
        if segment.dir and not path.startswith(("/", "~", "$")):
            path = os.path.join(segment.dir, path)
        if path:
            slash = "/" if path.endswith("/") else ""
            resolved.append(os.path.normpath(path).rstrip("/") + slash)
    return resolved


def main():
    data = json.load(sys.stdin)
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    command = (data.get("tool_input") or {}).get("command") or ""
    lines = []
    for segment in parse(command, data.get("cwd") or ""):
        if "--writes" in sys.argv[1:]:
            lines += [[p] for p in written_paths(segment)]
        elif segment.words:
            lines.append([segment.name, *segment.words[1:]])
    for line in lines:
        print("\t".join(re.sub(r"[\t\r\n]+", " ", word) for word in line))


if __name__ == "__main__":
    main()
