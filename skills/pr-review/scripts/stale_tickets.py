#!/usr/bin/env python3
"""The open tickets a landing makes false: each cites a path, a name or an object the diff retires.

Run in the repo: stale_tickets.py --tickets <export.json> [--objects <file>] <base> <head>
dream's digest.py imports the ticket reading and retired_names.
"""
import argparse
import collections
import json
import os
import re
import subprocess
from datetime import datetime

WORD = "[A-Za-z0-9_]"
BACKTICK = re.compile(r"`([^`\n]{3,60})`")
REQUIRED_FIELDS = ("id", "issue_type", "priority", "status", "created_at", "title")
TEXT_FIELDS = ("title", "description", "design", "acceptance_criteria", "notes")


def sh(*args):
    done = subprocess.run(args, capture_output=True, text=True)
    if done.returncode:
        raise SystemExit(f"{' '.join(args[:3])} failed: {done.stderr.strip()}")
    return done.stdout


def when(stamp):
    return datetime.fromisoformat(stamp.replace("Z", "+00:00")) if stamp else None


def load_tickets(path):
    with open(path) as f:
        tickets = json.load(f)
    for t in tickets:
        missing = [k for k in REQUIRED_FIELDS if k not in t]
        if missing:
            raise SystemExit(f"export: ticket {t.get('id', '?')} lacks {', '.join(missing)}; see --help")
        t["created_at"], t["closed_at"] = when(t["created_at"]), when(t.get("closed_at"))
    return {t["id"]: t for t in tickets}


def text(t):
    return " ".join(t.get(k) or "" for k in TEXT_FIELDS)


def have_commits(*oids):
    return not any(subprocess.run(["git", "cat-file", "-e", f"{o}^{{commit}}"], capture_output=True).returncode
                   for o in oids)


def tree_paths(commit):
    """Every file in the commit, and every folder with a trailing slash."""
    files = [p for p in sh("git", "ls-tree", "-r", "-z", "--name-only", commit).split("\0") if p]
    return {*files, *(p[:i + 1] for p in files for i, c in enumerate(p) if c == "/")}


def path_tails(paths):
    """Each path and every tail of it: a/b.ts gives a/b.ts and b.ts."""
    return {p[i:] for p in paths for i in [0, *(i + 1 for i, c in enumerate(p[:-1]) if c == "/")]}


def name_pattern(name):
    """Matches the name, never inside a longer word."""
    left, right = (rf"(?{look}{WORD})" if re.match(WORD, c) else "" for look, c in (("<!", name[0]), ("!", name[-1])))
    return re.compile(f"{left}{re.escape(name)}{right}")


def in_tree(name, head):
    """Whether any file at head holds the name, by name_pattern's rule."""
    word_left, word_right = (re.match(WORD, c) for c in (name[0], name[-1]))
    if word_left and word_right:
        search = ("-F", "-w", "-e", name)  # the same rule, several times faster than the expression below
    else:
        literal = re.sub(r"([][\\.^$*+?(){}|])", r"\\\1", name)
        search = ("-E", "-e", (rf"(^|[^{WORD[1:]})" if word_left else "") + literal
                  + (rf"($|[^{WORD[1:]})" if word_right else ""))
    found = subprocess.run(["git", "grep", "-q", *search, head], capture_output=True, text=True)
    if found.returncode > 1:
        raise SystemExit(f"git grep failed on {name}: {found.stderr.strip()}")
    return found.returncode == 0


def citing(tickets, cites):
    """A row for each ticket whose text matches a (label, pattern) of cites, naming every one it matches."""
    for t in tickets:
        body = text(t)
        if found := [label for label, rx in cites if rx.search(body)]:
            yield f"{t['id']} P{t['priority']} [{', '.join(found)}] {t['title'][:90]}"


def retired_names(base, head, tickets, live):
    """Backticked names removed from *.md between two commits, in no file at head and no path in
    `live`, the path_tails there; most removed first."""
    diff = sh("git", "diff", "--no-ext-diff", "--no-textconv", "--no-color", base, head, "--", "*.md")
    removed = collections.Counter(BACKTICK.findall(
        "\n".join(l for l in diff.splitlines() if l.startswith("-") and not l.startswith("---"))))
    return [t for t, _ in removed.most_common()
            if not re.search(r"\s", t) and t not in tickets
            and not {p := re.sub(r"^(\.\.?/)+", "", t), f"{p}/"} & live and not in_tree(t, head)]


def path_pattern(path, live):
    """Matches the path or a tail of it that names nothing in `live`, the path_tails at head.

    A bare word is a folder only with its slash, and a file only as a whole path.
    """
    def cited(tail):
        bare = tail.rstrip("/")
        slash = "" if bare == tail else "/?" if "/" in bare else "/"
        return re.escape(bare) + slash
    tails = [t for t in path_tails([path]) if t not in live and (t == path or re.search(r"[./]", t))]
    left = r"(?<![\w.@+-])" if tails else r"(?<![\w.@+/-])"
    return re.compile(rf"{left}(?:{'|'.join(map(cited, sorted(tails or [path])))})(?![\w-]|[./]\w)")


def object_pattern(oid):
    """Matches the ID across a line wrap, never inside a longer number or a child ID."""
    def edge(c):
        return r"\d" if c.isdigit() else r"\w"
    body = r"\s+".join(map(re.escape, oid.split()))
    return re.compile(rf"(?<!{edge(oid[0])}){body}(?!{edge(oid[-1])}|\.\d)")


def stale(tickets, base, head, objects):
    """Report lines: what the diff retires, then each open ticket citing any of it."""
    before, after = tree_paths(base), tree_paths(head)
    gone, live = sorted(before - after), path_tails(after)
    names = retired_names(base, head, tickets, live)
    cites = ([(f"path {p}", path_pattern(p, live)) for p in gone]
             + [(f"name {n}", name_pattern(n)) for n in names]
             + [(f"object {o}", object_pattern(o)) for o in objects])
    rows = list(citing((t for t in tickets.values() if not t["closed_at"]), cites))
    return [f"{len(gone)} files and folders gone, {len(names)} names retired, {len(objects)} objects given; "
            f"open tickets citing one: {len(rows)}", *rows]


def main():
    ap = argparse.ArgumentParser(epilog=(
        "--tickets is a JSON list, one object per ticket, dream's export shape. Required fields: "
        f"{', '.join(REQUIRED_FIELDS)}. Read when present: closed_at, {', '.join(TEXT_FIELDS[1:])}."))
    ap.add_argument("--tickets", required=True, help="the tracker's export of every ticket")
    ap.add_argument("--objects", help="a file of object IDs, one a line, whose data the diff changes")
    ap.add_argument("base")
    ap.add_argument("head")
    args = ap.parse_args()
    tickets, objects = load_tickets(args.tickets), []
    if args.objects:
        with open(args.objects) as f:
            objects = list(dict.fromkeys(line.strip() for line in f if line.strip()))
    os.chdir(sh("git", "rev-parse", "--show-toplevel").strip())
    if not have_commits(args.base, args.head):
        raise SystemExit(f"{args.base} or {args.head} is not a commit in this clone (git fetch)")
    fork = sh("git", "merge-base", args.base, args.head).strip()
    print("\n".join(stale(tickets, fork, args.head, objects)))


if __name__ == "__main__":
    main()
