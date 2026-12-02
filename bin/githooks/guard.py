#!/usr/bin/env python3
"""Ambient's pre-push guard: refuse a push that would publish a secret or a private token.

Git runs bin/githooks/pre-push before every push (through the shim bin/install-githooks writes into the
clone's git folder), and it execs this file with git's two arguments (the remote's name and URL) and the
push's ref lines on stdin. What the push would PUBLISH is scanned, and nothing else:

  content   every line the outgoing commits add (a merge: only the lines new against every parent)
  message   each outgoing commit's message, and the message of an annotated tag being pushed
  identity  each outgoing commit's author and committer ("Name <email>"), and a tag's tagger
  path      the paths of files the outgoing commits add, rename or copy
  ref       the names of the refs being pushed

"Outgoing" is every commit reachable from a pushed sha and from nothing this clone knows the remote holds.
What it holds is asked of the remote itself at push time: `git ls-remote <the URL git is pushing to>`,
every advertised ref kept that names a commit this clone has (one it lacks cannot be in what the push
sends), plus the pushed refs' old shas; then `git rev-list <pushed shas> --not <those>`. `ls-remote`
reads the list the remote shows to fetchers, which can differ from the one git's own push reads where a
host hides refs on one side (GitHub's pull refs can be fetched, not pushed). Either difference is safe: a
ref hidden from fetchers only means its history is judged again, and one shown only to fetchers names
what anyone who can read the remote can already fetch from it, so nothing under it is published by this
push. The clone's remote-tracking refs are never trusted: they record what was FETCHED, from wherever
the remote's name pointed then — a remote repointed at another repository keeps refs naming history the
new one has never seen. So a new branch is scanned only for what the remote does not hold yet — once
this clone has fetched what the remote holds — and a deletion publishes nothing. A clone BEHIND its
remote (another clone pushed; a pull request merged on the host) lacks the commits the remote's refs now
name, so the history under them is left out by nothing and is judged again as if this push sent it. A
refusal then counts the commits the remote's branches and tags name that this clone lacks, and names the
remedy, `git fetch <remote>`, ahead of any advice to change commits. The guard itself fetches nothing (a
partial clone's lazy fetching is off for its one look at the advertised commits): it does not change the
clone it guards.

Asking is a second connection to the remote, after git's own. When it fails — no network, a login that
does not answer, a host that refuses — the guard REFUSES the push rather than guess what the remote
holds. So with no network every push across it refuses here (git's own push needs that network too); a
push to a folder on this Mac asks the folder and needs none.

What is read does not depend on the clone's settings: the guard's own git runs with its output settings
pinned, the push's `-c` settings dropped and replace objects off (the ask too: a connection setting given
only as `git -c … push` does not reach it, so it belongs in the clone's config). Added lines come from
blob-to-blob diffs, which carry no path, so no .gitattributes entry can hide a file from the scan: a file
is skipped only when its blob is binary by git's own rule (a NUL byte in its first 8000 bytes).

Two scanners read the same items. gitleaks runs its default rules (bin/githooks/gitleaks.toml) as one
`gitleaks stdin` call from an empty private directory, so no .gitleaksignore of the clone is read and an
inline gitleaks:allow excuses nothing. The PRIVATE TOKEN LIST, ~/.variorum/private-tokens.txt, holds
literals and regular expressions that never enter the repo (the format: bin/githooks/private-tokens.example);
when it is absent, gitleaks scans alone, and the guard says so on every push. A match refuses the push,
naming the commit, the place and the class; a matched value is never printed, and a matched path or ref
name is masked. A missing gitleaks, a malformed list or a scanner that fails refuses too: a guard that
passes without looking is worse than none.

`git push --no-verify` skips the guard: that is a call for the person who owns the clone, never for an
agent. The one test seam can only make the guard refuse (AMBIENT_GUARD_TEST_NO_GITLEAKS=1 acts as if
gitleaks were absent). Python 3.9 or later (macOS's /usr/bin/python3), standard library only.
"""

import fnmatch
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
LIST_PATH = os.path.join(os.path.expanduser("~"), ".variorum", "private-tokens.txt")
LIST_SHOWN = "~/.variorum/private-tokens.txt"
EXAMPLE = "bin/githooks/private-tokens.example"
GITLEAKS_CONFIG = os.path.join(HERE, "gitleaks.toml")
GITLEAKS_FALLBACKS = ("/opt/homebrew/bin/gitleaks", "/usr/local/bin/gitleaks")
SCOPES = ("content", "message", "identity", "path", "ref")
CLASS_NAME = re.compile(r"^[A-Za-z0-9_.-]+$")
ZERO = re.compile(r"^0+$")
OBJECT_ID = re.compile(r"^[0-9a-f]{40}(?:[0-9a-f]{24})?$")
CREDENTIALS_IN_URL = re.compile(r"(://)[^/@\s]+@")
HUNK = re.compile(r"^@@ -\S+ \+(\d+)(?:,(\d+))? @@")
BINARY_HEAD = 8000
GITLINK = "160000"
MASK = "‹masked›"
MAX_SHOWN = 40
TAG = "pre-push guard"
BYPASS = ("`git push --no-verify` skips this guard — a call for the person who owns this clone, "
          "never for an agent.")

# The settings pinned for every git the guard runs, so no setting of the clone can reshape what it reads.
GIT_PINS = (
    ("core.quotePath", "false"),
    ("diff.noprefix", "false"),
    ("diff.mnemonicPrefix", "false"),
    ("diff.relative", "false"),
    ("color.ui", "false"),
)


class Refusal(Exception):
    """A reason to refuse that is not a match: the guard cannot do its job."""


def say(line=""):
    print(line, file=sys.stderr)


def pinned_env():
    env = dict(os.environ)
    # `git -c k=v push` hands the hook GIT_CONFIG_PARAMETERS, which would beat the pins below; the guard's
    # read-only git needs nothing from it. Replace refs would let git read a stand-in for an object the
    # push still sends, so they are off.
    env.pop("GIT_CONFIG_PARAMETERS", None)
    env["GIT_NO_REPLACE_OBJECTS"] = "1"
    base = int(env.get("GIT_CONFIG_COUNT", "0") or 0)
    for i, (key, value) in enumerate(GIT_PINS):
        env["GIT_CONFIG_KEY_%d" % (base + i)] = key
        env["GIT_CONFIG_VALUE_%d" % (base + i)] = value
    env["GIT_CONFIG_COUNT"] = str(base + len(GIT_PINS))
    # gitleaks reads a config from these before its defaults; the guard always names its own.
    env.pop("GITLEAKS_CONFIG", None)
    env.pop("GITLEAKS_CONFIG_TOML", None)
    return env


ENV = pinned_env()


def git(*args, check=True, input=None, env=None):
    proc = subprocess.run(["git", *args], input=None if input is None else input.encode("utf-8"),
                          stdout=subprocess.PIPE, stderr=subprocess.PIPE, env=ENV if env is None else env)
    if check and proc.returncode != 0:
        tail = proc.stderr.decode("utf-8", "replace").strip().splitlines()[-1:] or ["(no message)"]
        raise Refusal("git %s failed (%s)" % (args[0], tail[0]))
    return proc.stdout.decode("utf-8", "replace")


class Objects:
    """One `git cat-file --batch` for every object the guard reads."""

    def __init__(self):
        self.proc = subprocess.Popen(["git", "cat-file", "--batch"], stdin=subprocess.PIPE,
                                     stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, env=ENV)

    def get(self, oid):
        """(type, bytes), or (None, b"") for a missing object."""
        self.proc.stdin.write(oid.encode("ascii") + b"\n")
        self.proc.stdin.flush()
        header = self.proc.stdout.readline().decode("ascii", "replace").split()
        if len(header) != 3:
            return None, b""
        size = int(header[2])
        data = self.proc.stdout.read(size)
        self.proc.stdout.read(1)  # the newline after the object
        return header[1], data

    def close(self):
        try:
            self.proc.stdin.close()
        finally:
            self.proc.wait()


# ---------------------------------------------------------------------------------------------------
# The private list

class Entry:
    __slots__ = ("cls", "scopes", "rx")

    def __init__(self, cls, scopes, rx):
        self.cls, self.scopes, self.rx = cls, scopes, rx


def load_private_list(path):
    """(entries, keeps, starter), or None when there is no list. Never echoes a line's text."""
    if not os.path.isfile(path):
        return None
    try:
        with open(path, encoding="utf-8") as fh:
            lines = fh.read().splitlines()
    except (OSError, UnicodeDecodeError) as err:
        raise Refusal("the private token list (%s) cannot be read (%s)." % (LIST_SHOWN, type(err).__name__))

    def bad(n, why):
        return Refusal("the private token list (%s) has a malformed entry at line %d: %s. Fix that line "
                       "(its text is not printed here)." % (LIST_SHOWN, n, why))

    entries, keeps, starter = [], [], False
    for n, raw in enumerate(lines, 1):
        s = raw.strip()
        if not s or s.startswith("#"):
            continue
        if s == "!starter":
            starter = True
            continue
        parts = s.split(None, 1)
        if len(parts) != 2:
            raise bad(n, "expected '<class> lit:<text>', '<class> re:<regex>' or 'keep <class> <glob>'")
        head, rest = parts
        if head == "keep":
            kparts = rest.split(None, 1)
            if len(kparts) != 2 or not CLASS_NAME.match(kparts[0]):
                raise bad(n, "a keep line is 'keep <class> <path-glob>'")
            keeps.append((kparts[0], kparts[1].strip()))
            continue
        cls, _, scope_text = head.partition("@")
        if not CLASS_NAME.match(cls):
            raise bad(n, "a class name holds only letters, digits, '.', '_' and '-'")
        scopes = SCOPES
        if scope_text:
            scopes = tuple(x for x in scope_text.split(",") if x)
            if not scopes or any(x not in SCOPES for x in scopes):
                raise bad(n, "a scope is one or more of %s" % ", ".join(SCOPES))
        if rest.startswith("lit:"):
            text = rest[4:].strip()
            if not text:
                raise bad(n, "the literal is empty")
            rx = re.compile(re.escape(text), re.IGNORECASE)
        elif rest.startswith("re:"):
            text = rest[3:].strip()
            if not text:
                raise bad(n, "the regex is empty")
            try:
                rx = re.compile(text, re.IGNORECASE)
            except re.error as err:
                raise bad(n, "the regex does not compile (%s at position %s)" % (err.msg, err.pos))
            if rx.search("") is not None:
                raise bad(n, "the regex matches the empty string, so it would match everything")
        else:
            raise bad(n, "the pattern must start with lit: or re:")
        entries.append(Entry(cls, scopes, rx))
    return entries, keeps, starter


def kept(cls, path, keeps):
    return path is not None and any(k == cls and fnmatch.fnmatch(path, g) for k, g in keeps)


# ---------------------------------------------------------------------------------------------------
# What the push would publish

class Item:
    """One scanned string and where it lives (its text is never printed)."""
    __slots__ = ("scope", "commit", "where", "text", "path")

    def __init__(self, scope, commit, where, text, path=None):
        self.scope, self.commit, self.where, self.text, self.path = scope, commit, where, text, path


def read_updates(stream):
    return [tuple(parts) for parts in (line.split() for line in stream.read().splitlines()) if len(parts) == 4]


def git_fatal(stderr):
    """The line of a failed git's stderr worth showing (its last `fatal:` line, else its last line), with any
    password or token written into a URL masked."""
    lines = [l.strip() for l in stderr.decode("utf-8", "replace").splitlines() if l.strip()]
    fatal = [l for l in lines if l.startswith("fatal:")]
    line = (fatal or lines or ["(no message)"])[-1]
    return CREDENTIALS_IN_URL.sub(r"\1" + MASK + "@", line)


def held_commits(url):
    """(held, unfetched). `held`: the commits the push target holds right now, by its own advertisement —
    `git ls-remote` against the URL git is pushing to (the hook's second argument), kept to the commits this
    clone has (one it lacks cannot be in what the push sends). Never the clone's remote-tracking refs: those
    record what was fetched, from wherever the remote's name pointed then. A remote that cannot be asked
    refuses the push.

    `unfetched`: how many commits the remote's branches and tags name that this clone lacks (an annotated
    tag counted by the commit it peels to). History reachable only from those is left out by nothing, so it
    is judged again as if the push sent it; a refusal then names the remedy, a fetch. Only branches and tags
    count, because a fetch brings those and never a host's own refs (GitHub's pull refs), which would
    otherwise name a fetch that changes nothing."""
    proc = subprocess.run(["git", "ls-remote", "--", url], stdin=subprocess.DEVNULL, stdout=subprocess.PIPE,
                          stderr=subprocess.PIPE, env=ENV)
    if proc.returncode != 0:
        raise Refusal("the guard could not ask the remote what it already holds (git ls-remote: %s), so it "
                      "cannot tell what this push would publish. It asks over a second connection after "
                      "git's own; with no network, or a login that does not answer, every push refuses — "
                      "push again once the remote answers." % git_fatal(proc.stderr))
    advertised, by_ref = set(), {}
    for line in proc.stdout.decode("utf-8", "replace").splitlines():
        sha, _, ref = line.partition("\t")
        sha, ref = sha.strip(), ref.strip()
        if not OBJECT_ID.match(sha):
            continue
        advertised.add(sha)
        if ref.endswith("^{}"):
            by_ref[ref[:-3]] = sha  # the commit an annotated tag peels to stands for the tag
        else:
            by_ref.setdefault(ref, sha)
    if not advertised:
        return set(), 0
    # A partial clone would fetch every advertised commit it lacks from its promisor remote, one round trip
    # apiece, inside the hook, and write it into the clone; with lazy fetching off it answers "missing" and
    # fetches nothing (git 2.44 and later; an older git ignores the variable). This call only: the blob diffs
    # below need a partial clone's missing parent blobs.
    check = git("cat-file", "--batch-check", input="".join(sha + "\n" for sha in sorted(advertised)),
                env=dict(ENV, GIT_NO_LAZY_FETCH="1"))
    kinds = {parts[0]: parts[1] for parts in (line.split() for line in check.splitlines()) if len(parts) >= 2}
    held = {sha for sha, kind in kinds.items() if kind == "commit"}
    fetchable = {sha for ref, sha in by_ref.items() if ref.startswith(("refs/heads/", "refs/tags/"))}
    return held, sum(1 for sha in fetchable if kinds.get(sha) == "missing")


def outgoing_commits(url, updates):
    """(the commits the push would publish, how many commits the remote's branches and tags name that this
    clone has not fetched — see held_commits)."""
    tips, olds = [], []
    for _local_ref, local_sha, _remote_ref, remote_sha in updates:
        if ZERO.match(local_sha):
            continue  # a deletion publishes nothing
        final = git("rev-parse", "--verify", "-q", local_sha + "^{}", check=False).strip()
        kind = git("cat-file", "-t", final, check=False).strip() if final else ""
        if kind != "commit":
            raise Refusal("a pushed ref names a %s, not a commit (directly or through a tag); the guard "
                          "reads only commits and their tags, so it refuses." % (kind or "missing object"))
        tips.append(final)
        if not ZERO.match(remote_sha):
            old = git("rev-parse", "--verify", "-q", remote_sha + "^{commit}", check=False).strip()
            if old:
                olds.append(old)
    if not tips:
        return [], 0
    held, unfetched = held_commits(url)
    held |= set(olds)
    # On stdin, so a remote that advertises thousands of refs never meets the command line's limit.
    revs = "".join(tip + "\n" for tip in tips) + "".join("^" + sha + "\n" for sha in sorted(held))
    return git("rev-list", "--stdin", input=revs).split(), unfetched


def decode(data, encoding=None):
    if encoding:
        try:
            return data.decode(encoding)
        except (LookupError, UnicodeDecodeError):
            pass
    return data.decode("utf-8", "replace")


def without_stamp(ident):
    return re.sub(r" \d+ [+-]\d{4}$", "", ident)


def parse_commit(data):
    """(parents, author, committer, message) from a raw commit object."""
    head, _, body = data.partition(b"\n\n")
    parents, author, committer, encoding = [], b"", b"", None
    for line in head.split(b"\n"):
        if line.startswith(b" "):
            continue  # a multi-line header's continuation (a signature)
        key, _, value = line.partition(b" ")
        if key == b"parent":
            parents.append(value.decode("ascii", "replace"))
        elif key == b"author":
            author = value
        elif key == b"committer":
            committer = value
        elif key == b"encoding":
            encoding = value.decode("ascii", "replace")
    return (parents, without_stamp(decode(author, encoding)), without_stamp(decode(committer, encoding)),
            decode(body, encoding))


def raw_entries(out, combined):
    """(meta fields, paths) for each entry of `git diff-tree -z --raw` output."""
    tokens = out.split("\0")
    entries, i = [], 0
    while i < len(tokens):
        meta = tokens[i]
        if not meta.startswith(":"):
            i += 1
            continue
        fields = meta.lstrip(":").split()
        status = fields[-1]
        npaths = 2 if (not combined and status[:1] in ("R", "C")) else 1
        entries.append((fields, tokens[i + 1:i + 1 + npaths]))
        i += 1 + npaths
    return entries


def added_line_numbers(old, new):
    """The line numbers (1-based) of `new` that a blob-to-blob diff from `old` shows as added; None = all.
    A diff between two blob ids carries no path, so no attribute applies to it."""
    if old is None:
        return None
    out = git("diff", "--no-color", "--no-ext-diff", "--no-textconv", "--text", "-U0", old, new)
    lines = set()
    for line in out.split("\n"):
        m = HUNK.match(line)
        if m:
            start, count = int(m.group(1)), int(m.group(2)) if m.group(2) is not None else 1
            lines.update(range(start, start + count))
    return lines


def content_items(objects, commit, path, new, olds):
    """The added lines of one file of one commit. `olds` holds one blob id per parent (None where the file
    is not in that parent): a line counts only when it is new against every one of them."""
    kind, data = objects.get(new)
    if kind != "blob":
        raise Refusal("a blob the push sends could not be read (%s)." % new[:10])
    if b"\0" in data[:BINARY_HEAD]:
        return []  # binary by git's own rule: not read
    text = decode(data).split("\n")
    wanted = None
    for old in olds:
        numbers = added_line_numbers(old, new)
        if numbers is None:
            continue  # absent from that parent: every line is new against it
        wanted = numbers if wanted is None else wanted & numbers
    numbers = range(1, len(text) + 1) if wanted is None else sorted(wanted)
    return [Item("content", commit, "%s:%d" % (path, n), text[n - 1], path=path)
            for n in numbers if 0 < n <= len(text)]


def commit_items(objects, commit, parents):
    """The content and path items one commit adds."""
    items = []
    combined = len(parents) > 1
    base = ["diff-tree", "-r", "-z", "--raw", "--no-abbrev", "--no-commit-id", "--no-ext-diff", "--no-textconv"]
    if combined:
        out = git(*base, "-c", commit)
    elif parents:
        out = git(*base, "-M", "-C", parents[0], commit)
    else:
        out = git(*base, "--root", commit)
    nparents = max(len(parents), 1)
    for fields, paths in raw_entries(out, combined):
        modes, oids, status = fields[:nparents + 1], fields[nparents + 1:2 * nparents + 2], fields[-1]
        new, path = oids[-1], paths[-1]
        if ZERO.match(new) or modes[-1] == GITLINK:
            continue  # a deletion, or a submodule's pointer
        olds = [None if (ZERO.match(o) or m == GITLINK) else o for o, m in zip(oids[:-1], modes[:-1])]
        # A path publishes when the commit adds it, renames or copies to it — a merge: new against every parent.
        new_path = all(s == "A" for s in status) if combined else status[:1] in ("A", "R", "C")
        if new_path:
            items.append(Item("path", commit, "file path " + path, path, path=path))
        items.extend(content_items(objects, commit, path, new, olds))
    return items


def tag_items(objects, updates):
    """The tagger and message of every annotated tag a pushed ref names, through any chain of tags."""
    items = []
    for _local_ref, local_sha, _remote_ref, _remote_sha in updates:
        oid, seen = local_sha, set()
        while not ZERO.match(oid) and oid not in seen:
            seen.add(oid)
            kind, data = objects.get(oid)
            if kind != "tag":
                break
            head, _, message = data.partition(b"\n\n")
            target = None
            for line in head.split(b"\n"):
                key, _, value = line.partition(b" ")
                if key == b"object":
                    target = value.decode("ascii", "replace").strip()
                elif key == b"tagger":
                    items.append(Item("identity", oid, "tagger identity", without_stamp(decode(value))))
            for n, line in enumerate(decode(message).splitlines(), 1):
                items.append(Item("message", oid, "tag message, line %d" % n, line))
            if not target:
                break
            oid = target
    return items


def collect_items(commits, updates):
    items = []
    for local_ref, _local_sha, remote_ref, _remote_sha in updates:
        for ref in sorted({local_ref, remote_ref}):
            if ref and ref != "(delete)":
                items.append(Item("ref", None, "ref name " + ref, ref))
    objects = Objects()
    try:
        items.extend(tag_items(objects, updates))
        for commit in commits:
            kind, data = objects.get(commit)
            if kind != "commit":
                raise Refusal("an outgoing commit could not be read (%s) — the push cannot be checked." % commit[:10])
            parents, author, committer, message = parse_commit(data)
            items.append(Item("identity", commit, "author identity", author))
            items.append(Item("identity", commit, "committer identity", committer))
            for n, line in enumerate(message.rstrip("\n").split("\n"), 1):
                items.append(Item("message", commit, "commit message, line %d" % n, line))
            items.extend(commit_items(objects, commit, parents))
    finally:
        objects.close()
    return items


# ---------------------------------------------------------------------------------------------------
# The scanners

def private_findings(items, entries, keeps):
    found = []
    for it in items:
        for e in entries:
            if it.scope not in e.scopes:
                continue
            m = e.rx.search(it.text)
            if m is None or (it.scope == "content" and kept(e.cls, it.path, keeps)):
                continue
            col = (" col %d" % (m.start() + 1)) if it.scope in ("content", "message") else ""
            found.append((it.commit, it.where + col, e.cls, len(m.group(0)), it.scope, it.text))
    return found


def find_gitleaks():
    if os.environ.get("AMBIENT_GUARD_TEST_NO_GITLEAKS") == "1":
        return None
    found = shutil.which("gitleaks")
    if found:
        return found
    for candidate in GITLEAKS_FALLBACKS:
        if os.access(candidate, os.X_OK):
            return candidate
    return None


def gitleaks_findings(gl, items):
    """(findings, flagged): flagged holds the path and ref-name texts gitleaks matched, never printed.
    gitleaks reads exactly the items, one stdin line each, from a fresh empty directory that is also its
    ignore path, so nothing of the clone reaches it; each finding maps back to its item by line."""
    found, flagged = [], set()
    if not items:
        return found, flagged
    text = "\n".join(it.text.replace("\r", " ").replace("\n", " ") for it in items) + "\n"
    with tempfile.TemporaryDirectory(prefix="ambient-guard-") as empty:
        proc = subprocess.run(
            [gl, "stdin", "--no-banner", "--redact", "--no-color", "--report-format", "json", "--report-path", "-",
             "--config", GITLEAKS_CONFIG, "--gitleaks-ignore-path", empty, "--ignore-gitleaks-allow",
             "--exit-code", "0", "--log-level", "error"],
            input=text.encode("utf-8"), stdout=subprocess.PIPE, stderr=subprocess.PIPE, env=ENV, cwd=empty)
    if proc.returncode != 0:
        raise Refusal("gitleaks failed (exit %d) — the push cannot be checked." % proc.returncode)
    out = proc.stdout.decode("utf-8", "replace").strip()
    try:
        report = json.loads(out) if out else []
    except ValueError:
        raise Refusal("gitleaks gave a report this guard cannot read — the push cannot be checked.")
    for f in report if isinstance(report, list) else []:
        rule = "gitleaks:%s" % f.get("RuleID", "?")
        try:
            it = items[int(f.get("StartLine", 0)) - 1]
        except (ValueError, IndexError):
            found.append((None, "(scanned text)", rule, None, None, None))
            continue
        if it.scope in ("path", "ref"):
            flagged.add(it.text)
        found.append((it.commit, it.where, rule, None, it.scope, it.text))
    return found, flagged


# ---------------------------------------------------------------------------------------------------

def masker(entries, flagged):
    longest_first = sorted(flagged, key=len, reverse=True)

    def mask(s):
        for text in longest_first:
            s = s.replace(text, MASK)
        for e in entries:
            s = e.rx.sub(MASK, s)
        return s
    return mask


def printable(text):
    """Every control byte escaped, so a crafted path or ref name can never drive the terminal."""
    out = []
    for ch in text:
        code = ord(ch)
        if ch == "\n":
            out.append("\\n")
        elif ch == "\t":
            out.append("\\t")
        elif code < 0x20 or 0x7f <= code < 0xa0:
            out.append("\\x%02x" % code)
        else:
            out.append(ch)
    return "".join(out)


def main(argv):
    # git hands the hook the remote's name and the URL it is pushing to (for a push by URL, both are the
    # URL); the guard asks that URL what it holds.
    remote = argv[1] if len(argv) > 1 else "origin"
    url = argv[2] if len(argv) > 2 and argv[2] else remote
    updates = read_updates(sys.stdin)
    if not updates:
        return 0
    try:
        loaded = load_private_list(LIST_PATH)
        entries, keeps, starter = loaded if loaded is not None else ([], [], False)
        gl = find_gitleaks()
        if gl is None:
            raise Refusal("gitleaks is not installed, so the push cannot be checked for secrets "
                          "(on a Mac: brew install gitleaks).")
        if not os.path.isfile(GITLEAKS_CONFIG):
            raise Refusal("the guard's gitleaks config is missing (%s)." % GITLEAKS_CONFIG)
        commits, unfetched = outgoing_commits(url, updates)
        items = collect_items(commits, updates)
        leaks, flagged = gitleaks_findings(gl, items)
        found = private_findings(items, entries, keeps) + leaks
    except Refusal as why:
        say("%s: REFUSED — %s" % (TAG, printable(str(why))))
        say(BYPASS)
        return 1

    mask = masker(entries, flagged)
    if found:
        seen, rows = set(), []
        for commit, where, cls, length, _scope, _text in found:
            if (commit, where, cls) in seen:
                continue
            seen.add((commit, where, cls))
            rows.append((commit, printable(mask(where)), cls, length))
        say("%s: REFUSED — this push would publish %d match%s. Nothing was pushed."
            % (TAG, len(rows), "" if len(rows) == 1 else "es"))
        for commit, where, cls, length in rows[:MAX_SHOWN]:
            size = "" if length is None else "  (%d chars)" % length
            say("  %-10s  %s  [%s]%s" % ((commit or "-")[:10], where, cls, size))
        if len(rows) > MAX_SHOWN:
            say("  … and %d more" % (len(rows) - MAX_SHOWN))
        change = ("change the outgoing commits locally so the value never publishes (amend the commit, or reset "
                  "and commit again), then push again. A value that is meant to publish gets a keep line in %s."
                  % LIST_SHOWN)
        if unfetched:
            # The remote's own refs name commits this clone lacks, so the matches may sit in history the
            # remote already holds: the remedy is a fetch, never remaking published commits.
            say("The remote's branches and tags name %d commit%s this clone has not fetched, so commits the "
                "remote already holds may be among those judged above, as if this push sent them. Fetch "
                "first — `git fetch %s` — then push again: what the remote holds is then left out."
                % (unfetched, "" if unfetched == 1 else "s",
                   printable(CREDENTIALS_IN_URL.sub(r"\1" + MASK + "@", remote))))
            say("If the push still refuses once this clone has fetched, " + change)
        else:
            say(change[0].upper() + change[1:])
        if any(scope == "identity" for _c, _w, _cl, _l, scope, _t in found):
            say("A commit identity above is one the private list keeps from publishing. %s this clone's "
                "address to the one you publish under (for GitHub, the noreply address its email settings "
                "show: git config user.email <it>), then make the refused commits again under it: the last "
                "one with `git commit --amend --reset-author --no-edit`; several with `git rebase --exec "
                "'git commit --amend --reset-author --no-edit' <the remote branch they sit on>`. Only "
                "outgoing commits are judged; history the remote already holds is not, once this clone has "
                "fetched it." % ("If it still refuses once this clone has fetched, set" if unfetched else "Set"))
        say(BYPASS)
        return 1
    if loaded is None:
        scanners = "by gitleaks alone (no private list at %s; %s shows how to start one)" % (LIST_SHOWN, EXAMPLE)
    else:
        scanners = "by gitleaks and the private list"
        if starter:
            scanners += " — NOTE: the list is still the starter (shapes only); fill it, then delete its !starter line"
    say("%s: clean — %d commit%s (added lines, messages, identities, paths) and %d ref name%s scanned %s."
        % (TAG, len(commits), "" if len(commits) == 1 else "s",
           sum(1 for it in items if it.scope == "ref"), "" if sum(1 for it in items if it.scope == "ref") == 1 else "s",
           scanners))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
