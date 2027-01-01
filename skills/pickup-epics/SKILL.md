---
name: pickup-epics
description: Work through several already-planned epics as one run, from one coordinating session — the extension of `pickup-epic` that gives it more than one epic. One worker cap, landing queue, dream count and hibernation cover them all; epics can join or leave mid-run. Claude Code only. Use for "/pickup-epics <epic> <epic>…" with or without free text, "run epics X and Y together", "add epic Z to this run", "drop epic Z", and to resume a run that covers several epics from any one of them. A single epic is `pickup-epic`.
---

# Coordinate several epics as one run

Load `pickup-epic` first if it is not already in context. This skill says
only what differs with several epics; everything else there holds as written,
its project extension included. The run is one run: one coordinator, one
landing queue, one dream every 10 landings across all its epics, and every
pause, hibernation or pause of coordination covers all of them.

Read `pickup-epic`'s words this way:

- **The tree** is the trees of every epic in the run. An item of another epic
  in the run is not outside the tree, and its lanes, dependencies and holds
  work as they do within one epic.
- **The named epic**, where it says where the run state lives, and `<epic>`
  in a path, watcher file, session name or run-state command, is the **home
  epic**: the first one named at the first kickoff. It stays home until the
  run ends, even once finished or dropped.
- **The named epic**, in what the invocation authorises and forbids, is every
  epic in the run.
- **Under the named epic**, for an item this session files (`pickup-epic`
  § 5): under the epic in the run whose goal it serves. No single one → ask
  the user which. On a worker's `FILED`, an item outside every epic in the
  run → ask that too.
- **`/pickup-epic <epic>`**, in a command that starts or resumes this run —
  the `successor` timer's included — is `/pickup-epics <home epic>`.
- **An epic's stated order** (`pickup-epic` § 2) ranks only its own items.

## The epic list, pointers and coordinator field

**The epic list** is one entry in the home epic's run state, always there,
beside the cap (§ The cap and its slots):

```
## User instructions
- epics: <home> (home), <epic>, <epic> (dropping) — a `pickup-epics` run: load that skill before acting on this
- cap: default
```

The home epic stays on the list until the run ends, as `(home, dropping)`,
then `(home, dropped)`, or `(home, finished)`: only its mark changes, and its
field and run state stay. Any other epic's name goes when it leaves.

**A pointer** is the whole run state of every other epic on the list:

```
## User instructions
- run: this epic is part of a run kept on <home> — resume it with `/pickup-epics <home>`, never `/pickup-epic`
```

**The coordinator field** is set on every epic on the list, and cleared on
every one when the run ends. Where `pickup-epic` then clears the run state,
clear the pointers first.

Set the home epic's coordinator field first (`pickup-epic` § 4), then write
the list, the pointers and the other epics' fields; when any epic but the home
leaves, clear its field, then its pointer, then its name on the list. At every
`pickup-epic` § 1, make the pointers and fields match the list, so a change
cut off half-way is finished.

## Epics that may share a run

Check each epic at kickoff, and one joining later, before writing anything:

- **None contains another**, at any depth, by the tracker's parent field.
  One does → refuse, naming both.
- **One joining brings no run state** but a pointer to this home. Any other
  is a run of its own → change nothing, and ask what to do with it. At
  kickoff, § Kickoff and resume decides this instead.

## Kickoff and resume

`pickup-epic`'s check for another live coordinator comes first, as there.
Then read the run state of every epic named, following pointers:

- **No run state** → `pickup-epic` § 4, asking about every epic in one
  message and waiting for the answer.
- **One run, with an epic list** → `pickup-epic` § Resume, for the whole run,
  on its list as it stands. An epic named and not on the list joins it
  (below).
- **One run with no epic list**, a plain `pickup-epic` run → its epic named
  first: it becomes the home, the list is written, § Resume runs, and the
  others join. Not named first → change nothing, and tell the user to name it
  first.
- **More than one run** → change nothing, and ask which to resume.

A live plain run whose user asks its session to add an epic becomes this kind
of run the same way: its epic is the home.

## The cap and its slots

**The default cap is 4 × the epics in the run**, not counting a finished,
dropping or dropped one; it moves as epics join and leave. A cap the user gave
replaces it and does not move: when an epic joins or leaves, say what the cap
is. The `cap` entry reads `default`, never the number it works out to, or
`<N>, the user's`. A plain run taken over whose cap does not say which it is →
ask, in the message about the epics joining. A cap that falls below the slots
held stops no worker; nothing launches until fewer are held.

The slots are one pool, filled in `pickup-epic` § 6's order with one rule
ahead of it: **an epic with launchable work and no item holding a slot takes
the next free slot**, with its own first item in that order. Several such
epics → the one whose item comes first. Kaizen tickets count for no epic.

## Epics joining and leaving

- **Joining**, on the user's word at any time: the checks above, then the
  list, pointer and field, then `pickup-epic` § 1 and its fill step.
- **Dropping**, on the user's word: mark it `(dropping)`. Launch none of its
  items that never launched; every item already launched, a hibernated one
  included, carries on and lands as usual. One parked on an item that will
  now not launch → ask the user. When none is left, it leaves.
- **Finishing**: once every item under it is closed, the kaizen epic's aside,
  close its finished sub-epics as `pickup-epic` § 8 says, ask the user whether
  to close the epic itself, and it leaves whatever the answer. Do this when it
  happens, not at the end of the run.

The run finishes when no epic is left in it and `pickup-epic` § 8's
conditions hold: its report and its ending the run, with no question about closing an epic. Each was asked
about as it finished, and a dropped one is not closed.
