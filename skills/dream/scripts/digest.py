#!/usr/bin/env python3
"""Raw cross-PR facts for a window of merged PRs, for a dream pass to read.

Run from the repo root: digest.py --tickets <export.json> [--kaizen <epic>] (last <N> | <A>..<B> | <N>...)
"""
import argparse
import collections
import itertools
import json
import re
import subprocess
from dataclasses import dataclass
from datetime import datetime, timedelta

DATED = re.compile(r"(\d{4}-\d{2}-\d{2})\b")
NOTE_KINDS = {
    "answer": re.compile(r"^OWNER\b"),
    "correction": re.compile(r"^CORRECTION\b"),
    "question": re.compile(r"^(?:UNRESOLVED|SAVED_QUESTION)\b"),
}
SAVED = re.compile(r"^SAVED_QUESTION\b\s*([A-Z]{1,2}\b)?")
WITHDRAWN = re.compile(r"^CORRECTION: SAVED_QUESTION ([A-Z]{1,2}) withdrawn\b")
CHECKED = re.compile(r"^(?:[-*]\s+)?\**Checked:")
ANSWERED = re.compile(r"\b([A-Z]{1,2})\d*\b")
ANSWER_LETTER = re.compile(r"\b[A-Z]{1,2}\d\b")
IDENT = re.compile(r"\b[A-Z]{2,}[a-z]*\s?\d(?:[\w.+-]*\w)?|\b(?=\w*[A-Za-z])(?=\w*\d)\w+\b")
NOT_IDENT = re.compile(
    r"^(?:[0-9a-f]{7,}|[A-Za-z]\d{1,2}|\d+(?:\.\d+)?[A-Za-z]{1,3}|PRs?\s?\d+|\d+x|x\d+)$")
BACKTICK = re.compile(r"`([^`\n]{3,60})`")
PATH = re.compile(r"(?<![\w/:.])(?:[\w.-]+/)+[\w.-]+\.[A-Za-z]\w{0,5}\b")
FOLLOWUPS = re.compile(r"^##\s*Follow-?ups?\s*$(.*?)(?=^##\s|\Z)", re.S | re.M | re.I)
REQUIRED_FIELDS = ("id", "issue_type", "priority", "status", "created_at", "title")
OPTIONAL_FIELDS = ("parent", "closed_at", "description", "notes", "close_reason",
                   "dependencies (each {type, depends_on_id})", "metadata")
RECORD_KEY = "dream_record"
IN_PROGRESS = re.compile(r"DREAM [^:]*\(in progress\):")
ROWS_PER_SECTION = 60
LANDING_GRACE = timedelta(hours=1)
USAGE = "usage: digest.py --tickets <export.json> [--kaizen <epic>] (last <N> | <A>..<B> | <N>...)"


def sh(*args, check=True):
    return subprocess.run(args, capture_output=True, text=True, check=check).stdout


def merged_prs(fields, limit, *search):
    prs = json.loads(sh("gh", "pr", "list", "--state", "merged", "--limit", str(limit),
                        "--json", fields, *search))
    return prs, len(prs) < limit


def cut_short():
    raise SystemExit("gh's PR list stopped before the window's start; name its PRs instead")


def window(spec):
    """The window's PR numbers from `last N`, `A..B` or a list of numbers."""
    if len(spec) == 2 and spec[0] == "last" and spec[1].isdigit() and int(spec[1]) > 0:
        n = int(spec[1])
        merged, whole = merged_prs("number,mergedAt,updatedAt", max(100, 5 * n), "--search", "sort:updated-desc")
        latest = sorted(merged, key=lambda p: p["mergedAt"])[-n:]
        if not whole and (len(latest) < n or min(p["updatedAt"] for p in merged) > latest[0]["mergedAt"]):
            cut_short()
        return [p["number"] for p in latest]
    if len(spec) == 1 and (m := re.fullmatch(r"#?(\d+)\.\.#?(\d+)", spec[0])):
        lo, hi = int(m.group(1)), int(m.group(2))
        merged, whole = merged_prs("number", 1000)
        if not whole and min(p["number"] for p in merged) > lo:
            cut_short()
        return [p["number"] for p in merged if lo <= p["number"] <= hi]
    if spec and all(re.fullmatch(r"#?\d+", a) for a in spec):
        return [int(a.lstrip("#")) for a in spec]
    raise SystemExit(USAGE)


def when(stamp):
    return datetime.fromisoformat(stamp.replace("Z", "+00:00")) if stamp else None


def load_prs(nums):
    prs = [json.loads(sh("gh", "pr", "view", str(n), "--json",
                         "number,title,body,additions,deletions,files,mergedAt,mergeCommit"))
           for n in nums]
    unmerged = [p["number"] for p in prs if not p.get("mergedAt")]
    if unmerged:
        raise SystemExit(f"not merged: {' '.join(f'#{n}' for n in unmerged)}")
    for p in prs:
        p["mergedAt"] = when(p["mergedAt"])
    return sorted(prs, key=lambda p: p["mergedAt"])


def load_tickets(path):
    with open(path) as f:
        tickets = json.load(f)
    for t in tickets:
        missing = [k for k in REQUIRED_FIELDS if k not in t]
        if missing:
            raise SystemExit(f"export: ticket {t.get('id', '?')} lacks {', '.join(missing)}; see --help")
        t["created_at"], t["closed_at"] = when(t["created_at"]), when(t.get("closed_at"))
    return {t["id"]: t for t in tickets}


def parsed_notes(t):
    """(date match, line without its date, note kind or None) for each line of the ticket's notes."""
    parsed = []
    for line in (t.get("notes") or "").splitlines():
        m = DATED.match(line)
        body = line[m.end():].strip() if m else line.strip()
        parsed.append((m, body, next((k for k, rx in NOTE_KINDS.items() if rx.match(body)), None)))
    return parsed


def settled(question, later):
    """Whether a later note withdraws the question or answers it: by its letter when both carry one, else any answer."""
    letter = (saved := SAVED.match(question)) and saved.group(1)
    for _, body, kind in later:
        if letter and (w := WITHDRAWN.match(body)) and w.group(1) == letter:
            return True
        if kind == "answer":
            named = ANSWERED.findall(body.split(":", 1)[0])
            if not letter or not named or letter in named:
                return True
    return False


def parent_of(t):
    return t.get("parent") or "-"


def epic_of(t, tickets):
    """The nearest ancestor epic, by the parent field."""
    seen = set()
    while (p := parent_of(t)) in tickets and p not in seen:
        seen.add(p)
        t = tickets[p]
        if t["issue_type"] == "epic":
            return p
    return "-"


def text(t):
    return " ".join(t.get(k) or "" for k in ("title", "description", "notes"))


def squash(s):
    return re.sub(r"\s+", " ", s).strip()


def identifiers(s, ticket_ids):
    s = ticket_ids.sub(" ", s)
    found = {squash(m) for m in IDENT.findall(s)}
    return {t for t in found if not NOT_IDENT.match(t)} | set(BACKTICK.findall(s))


@dataclass
class Window:
    prs: list
    tickets: dict
    start: datetime
    end: datetime

    def __post_init__(self):
        self.tickets_end = self.end + LANDING_GRACE
        ts = self.tickets.values()
        self.created = [t for t in ts if self.start <= t["created_at"] <= self.tickets_end]
        self.closed = [t for t in ts if t["closed_at"] and self.start <= t["closed_at"] <= self.tickets_end]
        self.open_end = [t for t in ts if self.open_at(t)]
        self.active = {t["id"] for t in self.created + self.closed}
        ids = sorted(map(re.escape, self.tickets), key=len, reverse=True)
        self.ticket_ids = re.compile(rf"(?<![\w.-])(?:{'|'.join(ids) or '(?!)'})(?![\w-])")

    def open_at(self, t):
        return t["created_at"] <= self.tickets_end and (not t["closed_at"] or t["closed_at"] > self.tickets_end)

    def dated_inside(self, m):
        return bool(m) and str(self.start.date()) <= m.group(1) <= str(self.tickets_end.date())

    def unchecked(self, t):
        """Saved questions with no `Checked:` line before the next note, answered or not: dated inside the
        window, or undated on a ticket live in it."""
        live = t["id"] in self.active or self.open_at(t)
        parsed = parsed_notes(t)
        for i, (m, body, _) in enumerate(parsed):
            if SAVED.match(body) and (self.dated_inside(m) if m else live):
                rest = itertools.takewhile(lambda n: not n[2] and n[1] != "HANDOFF", parsed[i + 1:])
                if not any(CHECKED.match(b) for _, b, _ in rest):
                    yield body if m else f"(undated) {body}"

    def notes(self, t):
        """(kind, count, line) for each decision note: answers and corrections dated inside the window,
        their date stripped; questions not settled since, on a ticket live in it."""
        live = t["id"] in self.active or self.open_at(t)
        end = str(self.tickets_end.date())
        parsed = parsed_notes(t)
        for i, (m, body, kind) in enumerate(parsed):
            if kind == "question":
                if live and not (m and m.group(1) > end) and not settled(body, parsed[i + 1:]):
                    yield kind, 1, body
            elif kind and self.dated_inside(m):
                letters = set(ANSWER_LETTER.findall(body.split(":", 1)[0])) if kind == "answer" else ()
                yield kind, len(letters) or 1, body


def prs_section(w):
    return "PRs (merge order): number, +/-, files, title", [
        f"#{p['number']} +{p['additions']}/-{p['deletions']} {len({f['path'] for f in p['files']})}f "
        f"{p['title'][:120]}" for p in w.prs]


def hot_files_section(w):
    filecount = collections.Counter(path for p in w.prs for path in {f["path"] for f in p["files"]})
    hot_min = max(3, round(len(w.prs) * 0.3))
    return f"Hot files (touched by >= {hot_min} PRs)", [
        f"{c} {path}" for path, c in sorted(filecount.items(), key=lambda kv: (-kv[1], kv[0])) if c >= hot_min]


def flow_section(w):
    flow = collections.defaultdict(lambda: [0, 0])
    for t in w.created:
        flow[parent_of(t)][0] += 1
    for t in w.closed:
        flow[parent_of(t)][1] += 1
    rows = [f"{k} +{c}/-{d}  {w.tickets.get(k, {}).get('title', '')[:70]}"
            for k, (c, d) in sorted(flow.items(), key=lambda kv: -sum(kv[1])) if c + d >= 3]
    return (f"Ticket flow: created {len(w.created)}, closed {len(w.closed)}, open at window end "
            f"{len(w.open_end)}; per parent (created/closed), parents with >= 3 movements"), rows


def created_section(w):
    return "Tickets created in window: id | parent | type | P | status-at-end | title", [
        f"{t['id']} | {parent_of(t)} | {t['issue_type']} | P{t['priority']} | "
        f"{'open' if w.open_at(t) else 'closed'} | {t['title'][:110]}"
        for t in sorted(w.created, key=lambda t: t["id"])]


def close_reasons_section(w):
    return "Close reasons in window", [
        f"{t['id']}: {r[:220]}" for t in w.closed if (r := (t.get("close_reason") or "").strip())]


def decisions_section(w):
    tally, lines = [], []
    for t in w.tickets.values():
        notes = list(w.notes(t))
        if notes:
            c = collections.Counter()
            for k, n, _ in notes:
                c[k] += n
            tally.append((sum(c.values()), t["id"], c))
            lines += [f"{t['id']}: {l[:200]}" for _, _, l in notes]
    rows = [f"{i} " + " ".join(f"{k}s {c[k]}" for k in NOTE_KINDS) for _, i, c in sorted(tally, reverse=True)]
    return ("Decision notes in window: per ticket (answers counted by answer letter; questions still open, "
            "neither answered nor withdrawn), then each line"), rows + ["lines:"] + lines


def unchecked_section(w):
    return "Saved questions with no `Checked:` line, answered or not: dated in window, or undated on a live ticket", [
        f"{t['id']}: {body[:200]}" for t in w.tickets.values() for body in w.unchecked(t)]


def recurring(label, extract, mn):
    def section_(w):
        idx = collections.defaultdict(set)
        for t in w.tickets.values():
            if t["id"] in w.active or w.open_at(t):
                for tok in extract(w, text(t)):
                    idx[tok].add(t["id"])
        rows = []
        for tok, ids in idx.items():
            epics = {epic_of(w.tickets[i], w.tickets) for i in ids}
            if len(ids) >= mn and len(epics) >= 2 and ids & w.active:
                rows.append((len(ids), tok, sorted(ids), len(epics)))
        return f"{label}: in >= {mn} tickets under >= 2 epics, >= 1 active in window", [
            f"{tok} ({n} tickets, {ne} epics): {' '.join(ids[:10])}"
            for n, tok, ids, ne in sorted(rows, reverse=True)]
    return section_


def inversions_section(w):
    return "Priority inversions at window end: instance more urgent than its open caused-by mechanism", [
        f"{t['id']} P{t['priority']} -> mechanism {m['id']} P{m['priority']} {m['title'][:80]}"
        for t in w.open_end for d in t.get("dependencies") or []
        if d.get("type") == "caused-by" and (m := w.tickets.get(d["depends_on_id"]))
        and w.open_at(m) and m["priority"] > t["priority"]]


def retired_section(w):
    oids = [(p.get("mergeCommit") or {}).get("oid") for p in (w.prs[0], w.prs[-1])]
    title = "Retired vocabulary: backticked terms removed from *.md, absent from the tree at window end"
    if not all(oids):
        return f"{title}: skipped, a PR has no merge commit", []
    if any(subprocess.run(["git", "cat-file", "-e", f"{o}^{{commit}}"], capture_output=True).returncode
           for o in oids):
        return f"{title}: skipped, the merge commits are not in this clone (git fetch)", []
    s0, s1 = f"{oids[0]}~1", oids[1]
    diff = sh("git", "diff", s0, s1, "--", "*.md")
    removed = collections.Counter(BACKTICK.findall(
        "\n".join(l for l in diff.splitlines() if l.startswith("-") and not l.startswith("---"))))
    retired = [t for t, _ in removed.most_common(200)
               if not re.search(r"\s", t) and t not in w.tickets
               and subprocess.run(["git", "grep", "-q", "-F", t, s1], capture_output=True).returncode == 1]
    rows = [f"{t['id']} P{t['priority']} [{', '.join(found[:4])}] {t['title'][:90]}"
            for t in w.open_end if (found := [r for r in retired if r in text(t)])]
    return f"{title} ({len(retired)}): {' '.join(retired[:60])}; open tickets still citing one", rows


def followups_section(w):
    return "PR follow-ups sections", [
        f"#{p['number']}: {squash(m.group(1))[:500]}"
        for p in w.prs if (m := FOLLOWUPS.search(p.get("body") or ""))]


def record_section(epic):
    def section_(w):
        if not epic:
            return "Previous dream's record: no kaizen epic given", []
        record = (w.tickets[epic].get("metadata") or {}).get(RECORD_KEY)
        if not record:
            return f"Previous dream's record ({epic}): none, first run", []
        named = [w.tickets[i] for i in dict.fromkeys(w.ticket_ids.findall(record)) if i != epic]
        state = ("IN PROGRESS: that run was interrupted; carry on from it (dream § 5)"
                 if IN_PROGRESS.match(record) else "finished")
        return (f"Previous dream's record ({epic}), {state}; then each ticket it names: "
                "id | status now | P | title"), [
            record, *(f"{t['id']} | {t['status']} | P{t['priority']} | {t['title'][:110]}"
                      for t in named)]
    return section_


SECTIONS = [
    prs_section, hot_files_section, flow_section, created_section, close_reasons_section,
    decisions_section, unchecked_section,
    recurring("Recurring identifiers", lambda w, s: identifiers(s, w.ticket_ids), 3),
    recurring("Recurring code paths in ticket text", lambda w, s: set(PATH.findall(s)), 4),
    inversions_section, retired_section, followups_section,
]


def digest(nums, tickets_path, kaizen=None):
    prs = load_prs(nums)
    tickets = load_tickets(tickets_path)
    if kaizen and kaizen not in tickets:
        raise SystemExit(f"kaizen epic {kaizen} not found")
    w = Window(prs, tickets, prs[0]["mergedAt"], prs[-1]["mergedAt"])
    out = [f"# Dream digest: {len(prs)} PRs #{prs[0]['number']}..#{prs[-1]['number']}, "
           f"window {w.start:%Y-%m-%d %H:%M} .. {w.end:%Y-%m-%d %H:%M}",
           f"Ticket state is as of window end plus {LANDING_GRACE}, so closes at landing count; "
           f"priority is current. Each section stops at {ROWS_PER_SECTION} rows."]
    for s in SECTIONS + [record_section(kaizen)]:
        title, rows = s(w)
        more = [f"... {len(rows) - ROWS_PER_SECTION} more"] if len(rows) > ROWS_PER_SECTION else []
        out += [f"\n## {title}", *rows[:ROWS_PER_SECTION], *more]
    return "\n".join(out)


def main():
    ap = argparse.ArgumentParser(usage=USAGE, epilog=(
        "--tickets is a JSON list, one object per ticket. Required fields: "
        f"{', '.join(REQUIRED_FIELDS)}. Read when present: {', '.join(OPTIONAL_FIELDS)}. "
        "Timestamps are ISO 8601."))
    ap.add_argument("--tickets", required=True, help="the tracker's export of every ticket")
    ap.add_argument("--kaizen")
    ap.add_argument("window", nargs="*")
    args = ap.parse_args()
    nums = window(args.window)
    if not nums:
        raise SystemExit("no merged PRs in that window")
    print(digest(nums, args.tickets, args.kaizen))


if __name__ == "__main__":
    main()
