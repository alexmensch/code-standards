---
name: dream
description: Step back from a window of merged PRs and find what no single session saw — trends, repeated mistakes, inefficiencies, stale context, plan problems — plus direct feedback on the owner's own consistency, kept apart from feedback on the process, as a short lettered report the owner approves by letter. Approved items become tracker edits or new tickets under a standing kaizen (continuous-improvement) epic, each re-checked by the next two dreams. Needs a tracker skill that maps its ticket export, and GitHub. Use for "/dream last <N>", "/dream <A>..<B>", "/dream <PRs>", and when `pickup-epic` launches it every 10 landings.
---

# Dream

A step back over a window of merged PRs. Each worker saw its own ticket and
the coordinator saw its epic; this pass looks across them. It is a loose
pass on purpose: the report's shape is fixed, what you look at is yours to
choose. Load the project's tracker skill now.

**Project extension.** If the available skills include one whose name ends
`-dream` and that is scoped to this repository, load it now. It names the
project skills to load before verifying a lead, and the kaizen epic. With
none, the run has no kaizen epic: KAIZEN CHECK says `no kaizen epic`, and
§ 4 asks the owner where each new ticket goes.

## 1. The window

The argument is `last <N>`, a range `<A>..<B>` (the merged PRs numbered
inside it), or a list of PRs: `<N>` in the current repo, `<repo>#<N>` under
the same owner, `<owner>/<repo>#<N>` under any. `pickup-epic` launches this
with the PRs landed since its previous dream, followed by ` — coordinated by
"<name>"`: `<name>`, inside the quotes and exactly as written, is the
coordinating session (§ 6), and is no part of the window. The window is
written as given wherever this skill says `<window>`.

## 2. The digest

Write the tracker's export of every ticket to a temp file — the tracker
skill maps "export every ticket in the dream shape", whose fields
`digest.py --help` lists. Then, from the repo root:

```bash
python3 -I <this skill's folder>/scripts/digest.py --tickets <export> [--kaizen <epic>] <window> > <a temp file>
```

Read all of it. It is raw material: PRs and hot files, the ticket flow,
dated decision notes (`pickup-task`'s `OWNER` and `CORRECTION` lines, open
questions), saved questions with no `Checked:` line, identifiers and code paths recurring across epics, `caused-by`
priority inversions, doc terms retired while open tickets still cite them,
PR follow-ups, and the previous dream's record with every ticket it names.
None of it is a checklist and none of it carries an expected finding.
Follow whatever stands out in this window, including what no section was
built to show, and leave the rest.

## 3. The pass — read-only until the owner approves

- **Write nothing** until § 4. Read whatever helps: the tracker, `git`,
  `gh`, the repo's READMEs, agent instructions and skills.
- **Pick your leads.** You need not check every section or every
  candidate; a sample that turns up the window's few real problems beats an
  audit. Aim for about 25 tool calls after the digest.
- **Confirm before proposing**: a lead becomes an item once a read or a
  second signal backs it. Drop what you cannot confirm. Before reporting a
  ticket as parked or held, read the `pickup-epic` run state on the epic
  its run was named on — an ancestor, not always the parent: the
  coordinator's holds and relaunch events live there, not in the ticket,
  and only as the run stands now.
- **Ticket state is as of the window's end.** A problem resolved since is
  still worth a line saying so: that is calibration.
- **Never re-litigate an owner decision recorded in the window.** A
  follow-on it implies is fair.
- **History is the previous record only** — never earlier reports. An item
  it rejected comes back only on new evidence, and says what is new.

**What makes an item**: it changes something going forward — open work, a
context artifact (README, agent instructions, memory, skill) or the process
— and it is confirmed. Rank by how much open work it changes. No count, no
padding. Shapes that have paid off: a ticket that should wait for a design
session; the same mistake three or more times wanting a mechanism
(`code-craft` § Bug classes); a process costing time; a README, skill or
ticket the window made false. One item per run may prune the kaizen epic.

**Feedback, in two blocks** — direct, not softened, from the decision notes.
Each point goes in one block, by who could have acted differently:

- **For you** — only what the owner did and could do differently: an answer
  that contradicted a written rule or their own earlier answer when the
  question showed it, say. `none` is valid. Plus the volume of answers.
- **For the process** — which revisions had which cause (new evidence is
  healthy; others seen so far: a worker's count or premise was wrong, scope
  moved, an answer contradicted a written rule, an answer recorded before the
  owner's follow-up was settled, a stale description). Then the one to three
  inconsistencies or avoidable questions most worth fixing that a worker, the
  coordinator or the question's format caused, each with the process change
  that would have prevented it. A conflict the question did not show the
  owner belongs here. A process change that has not landed and that no
  open ticket covers is a lettered item, so approving it files it; the line
  here gives its letter, or the ticket or PR that covers it.

**Kaizen check** — for each kaizen ticket the previous record carries, open
or closed: did the problem it targets recur in this window? `worked`, `no
change` or `regressed`. At its second check it also becomes an item:
**standardise** it into the skill, README or agent instructions that should
own it, if it worked; otherwise **drop** it.

## The report

Open with an ASCII-art banner drawn from this window's contents — whatever
it suggests. Then this shape, readable in under a minute:

```text
WINDOW: <window> (<N> PRs, <date span>)
SIGNALS USED: <what carried the findings>

A. <one-line headline>
   Why: <one line of evidence, with IDs>
   Do: <one line: the concrete action>

B. ...

FOR YOU
   Volume: <owner answers in the window; how many tickets needed 3+>
   <a line per thing the owner did and could do differently, with IDs;
   or "none">

FOR THE PROCESS
   Revisions by cause: <only causes that occurred, with counts>
   <1–3 lines, each a worker, coordinator or question-format point, with IDs
   and its process change: "→ <letter>", or the ticket or PR covering it;
   or "none">

KAIZEN CHECK: <each carried ticket: worked | no change | regressed; "first run"; or "no kaizen epic">

DROPPED: <count only, with the reasons in brief>
```

The owner approves, rejects or amends by letter.

## 4. Acting on approved letters

Act only on what the owner approved, as they amended it.

- **An edit to an existing ticket** — priority, dependency, description,
  close, note — is written directly with the tracker's operations.
- **A change to any file** becomes a new ticket under the kaizen epic, never
  a file change or PR from this session. Write it shovel-ready by
  `pickup-task` § 2; what the Do line leaves open, ask the owner.
- **An approved standardise** files its ticket and closes the kaizen ticket
  naming it; **an approved drop** closes it with the reason.

## 5. The record

The kaizen epic's `dream_record` field — the tracker skill maps the
operation — holds one line:

```text
DREAM <window>[ (in progress)]: approved <letter> → <full ID> (filed | <what changed>), …; rejected <letter> <headline>, …; kaizen <ID> checked <0|1>, …[; run state <what this dream made wrong in it> — <what holds now>, from "<the owner's words that decided it>"[ answering "<the text>"], …]
```

- **After every approved write in § 4**, and every answer that makes the run
  state wrong, replace it marked `(in progress)`:
  what this run has written so far, with the previous record's rejects and
  kaizen entries carried unchanged. A session removed mid-run then leaves
  every ticket it wrote named.
- **Once the owner says they are done**, replace it without the mark:
  `kaizen` lists every ticket this run filed under the kaizen epic, checked
  0, and every carried ticket with its new count, dropping any now at 2.

`run state` is for a dream a coordinator launched: one entry per fact in the
`pickup-epic` run state that an answer made wrong — an item no longer to
launch, an order, a deadline. `answering` is for words that only pick or
agree (`pickup-epic` § Crediting the user), with the item's Do line or the
question they answer. Left out with none, and never carried to the
next dream's record.

**Launched over a window whose record is in progress**, the previous run
was interrupted: carry on from it — never redo a write it names — and read
its carried entries as the previous record's.

The record is the only history the next dream reads, and what
`pickup-epic` reads to learn which tickets the dream filed and wrote, and
what it made wrong in the run state.

## 6. The end

Once every letter is settled — acted on, or rejected — ask the owner whether
they are done, and end the turn — unless they have said so since the report.
They say so with a letter unsettled → ask about that letter first. Until they
have said so and every letter is settled, close no record and send nothing.
Then close the record (§ 5), when there is a kaizen epic.

**Launched with no coordinator**, that is the end: send nothing.

**Launched by one**, next send `<name>` one message with `SendMessage`, then
tell the owner it was sent, and that the coordinator carries on from it:

```text
DREAM_DONE <window>
OWNER: "<the owner's words saying they are done>"
FILED: <ID> <title>, … | none
CHANGED: <ID> (<what changed>), … | none
RUN STATE: <each `run state` entry> | none
```

The closed record is the source of every line but `OWNER:` and the titles; with
no kaizen epic, write them as it would hold them.

The send fails → give the owner the message in full, to relay to the
coordinator.

**`NOTE dream-<epic> — coordinated by "<name>"`** from the coordinating
session, maybe a new one: `<name>` replaces the old one. `DREAM_DONE` already
sent or its send failed → send it again, to `<name>`, since the first may be
lost.
