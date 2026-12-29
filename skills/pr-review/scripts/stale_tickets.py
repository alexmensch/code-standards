#!/usr/bin/env python3
"""Ticket-export reading and retired names, shared with dream's digest.py."""
import collections
import json
import re
import subprocess
from datetime import datetime

BACKTICK = re.compile(r"`([^`\n]{3,60})`")
REQUIRED_FIELDS = ("id", "issue_type", "priority", "status", "created_at", "title")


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
    return " ".join(t.get(k) or "" for k in ("title", "description", "notes"))


def have_commits(*oids):
    return not any(subprocess.run(["git", "cat-file", "-e", f"{o}^{{commit}}"], capture_output=True).returncode
                   for o in oids)


def retired_names(base, head, tickets):
    """Backticked names removed from *.md between two commits and absent from the tree at head, most removed first."""
    diff = sh("git", "diff", base, head, "--", "*.md")
    removed = collections.Counter(BACKTICK.findall(
        "\n".join(l for l in diff.splitlines() if l.startswith("-") and not l.startswith("---"))))
    return [t for t, _ in removed.most_common(200)
            if not re.search(r"\s", t) and t not in tickets
            and subprocess.run(["git", "grep", "-q", "-F", t, head], capture_output=True).returncode == 1]
