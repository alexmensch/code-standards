#!/usr/bin/env python3
"""The open tickets a landing makes false: each cites a file, a name or an object the diff retires.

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


def sh(*args, check=True):
    return subprocess.run(args, capture_output=True, text=True, check=check).stdout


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


def live_paths(head):
    """Every file at head, and every tail of its path: a/b.ts gives a/b.ts and b.ts."""
    return {"/".join(parts[i:]) for p in sh("git", "ls-tree", "-r", "-z", "--name-only", head).split("\0") if p
            for parts in [p.split("/")] for i in range(len(parts))}


def name_pattern(name):
    """Matches the name, never inside a longer word."""
    left, right = (rf"(?{look}{WORD})" if re.match(WORD, c) else "" for look, c in (("<!", name[0]), ("!", name[-1])))
    return re.compile(f"{left}{re.escape(name)}{right}")


def in_tree(name, head):
    """Whether any file at head holds the name, by name_pattern's rule in the POSIX syntax git grep takes."""
    left = rf"(^|[^{WORD[1:]})" if re.match(WORD, name[0]) else ""
    right = rf"($|[^{WORD[1:]})" if re.match(WORD, name[-1]) else ""
    literal = re.sub(r"([][\\.^$*+?(){}|])", r"\\\1", name)
    found = subprocess.run(["git", "grep", "-q", "-E", "-e", f"{left}{literal}{right}", head],
                           capture_output=True, text=True)
    if found.returncode > 1:
        raise SystemExit(f"git grep failed on {name}: {found.stderr.strip()}")
    return found.returncode == 0


def citing(tickets, cites):
    """A row for each ticket whose text matches a (label, pattern) of cites, naming every one it matches."""
    for t in tickets:
        body = text(t)
        if found := [label for label, rx in cites if rx.search(body)]:
            yield f"{t['id']} P{t['priority']} [{', '.join(found)}] {t['title'][:90]}"


def retired_names(base, head, tickets):
    """Backticked names removed from *.md between two commits, in no file or path at head, most removed first."""
    live = live_paths(head)
    diff = sh("git", "diff", "--no-ext-diff", "--no-textconv", "--no-color", base, head, "--", "*.md")
    removed = collections.Counter(BACKTICK.findall(
        "\n".join(l for l in diff.splitlines() if l.startswith("-") and not l.startswith("---"))))
    return [t for t, _ in removed.most_common()
            if not re.search(r"\s", t) and t not in tickets and re.sub(r"^(\.\.?/)+", "", t) not in live
            and not in_tree(t, head)]


def deleted_files(base, head):
    """Paths in base and not in head; a renamed file's old path is one."""
    return [p for p in sh("git", "diff", "--no-renames", "--diff-filter=D", "--name-only", "-z",
                          base, head).split("\0") if p]


def path_pattern(path, live):
    """Matches the path or a tail of it that names no file in `live`, the live_paths at head."""
    parts = path.split("/")
    tails = ["/".join(parts[i:]) for i in range(len(parts) - 1, 0, -1)]
    tail = next((t for t in tails + [path] if t not in live and (t == path or re.search(r"[./]", t))), None)
    left, cited = (r"(?<![\w.@+-])", tail) if tail else (r"(?<![\w.@+/-])", path)
    return re.compile(rf"{left}{re.escape(cited)}(?![\w-]|[./]\w)")


def object_pattern(oid):
    """Matches the ID across a line wrap, never inside a longer number or a child ID."""
    def edge(c):
        return r"\d" if c.isdigit() else r"\w"
    body = r"\s+".join(map(re.escape, oid.split()))
    return re.compile(rf"(?<!{edge(oid[0])}){body}(?!{edge(oid[-1])}|\.\d)")


def stale(tickets, base, head, objects):
    """Report lines: what the diff retires, then each open ticket citing any of it."""
    files, names = deleted_files(base, head), retired_names(base, head, tickets)
    live = live_paths(head)
    cites = ([(f"file {p}", path_pattern(p, live)) for p in files]
             + [(f"name {n}", name_pattern(n)) for n in names]
             + [(f"object {o}", object_pattern(o)) for o in objects])
    rows = list(citing((t for t in tickets.values() if not t["closed_at"]), cites))
    return [f"{len(files)} files deleted or renamed, {len(names)} names retired, {len(objects)} objects given; "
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
