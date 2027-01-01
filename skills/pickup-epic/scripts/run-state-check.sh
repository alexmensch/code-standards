#!/usr/bin/env bash
# Checks a staged run state against SKILL.md § The run state: its fixed headings, one entry per key under each, a listed run mark, a `Checked:` line on each question, and the size limit.
# Usage: run-state-check.sh <file>   prints each fault and exits 1; prints nothing and exits 0 when it may be written.

set -uo pipefail

limit=16000

[ $# -eq 1 ] || { echo "usage: run-state-check.sh <file>"; exit 1; }
[ -s "$1" ] && [ -r "$1" ] || { echo "no run state to read at $1"; exit 1; }
skill="$(dirname "$0")/../SKILL.md"
fixed=$(awk '/^## / {on = /^## The run state/} on && /^- `## [^`]+`/ {split($0, part, "`"); print part[2]}' "$skill")
[ -n "$fixed" ] || { echo "no run-state headings listed in $skill"; exit 1; }

marks=$(awk '/^- `## / {on = /^- `## Run mark`/; sub(/^- `[^`]*`/, "")} on' "$skill" | grep -o '`[A-Z][A-Z ]*`' | tr -d '`')
[ -n "$marks" ] || { echo "no run marks listed in $skill"; exit 1; }

faults=$(
  FIXED="$fixed" MARKS="$marks" awk '
    function unchecked() {if (question != "") print "no Checked: line on the question: " substr(question, 1, 80); question = ""}
    BEGIN {n = split(ENVIRON["FIXED"], names, "\n"); for (i = 1; i <= n; i++) known[names[i]] = 1; m = split(ENVIRON["MARKS"], marks, "\n")}
    /^#+[ \t]/ || /^##/ {
      unchecked()
      headed = 1
      if (!($0 in known)) print "unknown heading: " $0
      else if (++seen[$0] == 2) print "repeated heading: " $0
      heading = $0
      next
    }
    heading == "## Questions" && /^[^ \t]/ {unchecked(); question = $0; sub(/^- /, "", question)}
    heading == "## Questions" && /^[ \t]+([-*][ \t]+)?\**Checked:/ {question = ""}
    heading == "## Run mark" && /^[^ \t]/ {
      mark = $0; sub(/^- /, "", mark); listed = 0
      for (i = 1; i <= m; i++) if (mark == marks[i] || index(mark, marks[i] ":") == 1 || index(mark, marks[i] " ") == 1) listed = 1
      if (!listed) print "unknown run mark: " substr(mark, 1, 80)
    }
    heading != "" && /^[^ \t:][^:]*:/ {
      key = $0; sub(/^- /, "", key); sub(/:.*/, "", key)
      if (++entries[heading, key] == 2) print "repeated entry under " heading ": " key
    }
    !headed && /[^ \t]/ {print "text before the first heading: " substr($0, 1, 80); headed = 1}
    END {unchecked(); if (!headed) print "no heading in the run state"}' "$1" \
    || echo "could not read the headings of $1"
  # Dropping UTF-8 continuation bytes counts characters in any locale; jq -Rs miscounts one split across its read buffer.
  size=$(LC_ALL=C tr -d '\200-\277' < "$1" | wc -c | tr -d ' ') || size=''
  if [ -z "$size" ]; then echo "could not measure $1"
  elif [ "$size" -gt "$limit" ]; then echo "$size characters, over the limit of $limit"; fi
)
[ -z "$faults" ] || { printf '%s\n' "$faults"; exit 1; }
