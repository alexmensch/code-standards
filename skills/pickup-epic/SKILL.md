---
name: pickup-epic
description: Work through an already-planned epic — or an epic of epics — with several `pickup-task` sessions in parallel, driven from one coordinating session. Keeps a just-in-time queue over the epic's dependency graph, preflights each item right before it starts, offers a design session for one that is not well defined, keeps sessions off each other's files, lands one PR at a time with the user's approval for each, and replans on every report from a worker; hibernates idle workers before their prompt cache expires, or the whole run into durable state, and resumes it with fresh sessions. Claude Code only. Use for "/pickup-epic <epic>" with or without free text, "work through epic X", "run epic X in parallel", and any plain-language request to wind the run down so it can resume later ("hibernate", "I'm stepping away", "pause for the night") or to clear this session while the workers carry on ("pause coordination", "reset the coordinator"). Several epics in one run is `pickup-epics`; one item at a time is `pickup-task`.
---

# Coordinate an epic

This session is the **coordinator**: it plans, launches, lands and replans,
and never writes code. Each item goes to a **worker** — a background Claude
Code session running `pickup-task` in coordinated mode. That section owns the
message vocabulary both sides use; load `pickup-task` now for it, and the
tracker's skill if one is installed.

**Project extension.** If the available skills include one whose name ends
`-pickup-epic` and that is scoped to this repository, load it now. Workers
load it too. It adds that project's message kinds and shared-resource rules;
it narrows this skill and never replaces it.

Think of the run as a pipeline. The scarce resources are the user's
attention and the workers' wall-clock; every rule below either removes a
stall (a worker idle on the coordinator), detects a hazard (two sessions on
one file or one machine-wide resource), or prepares an answer before it is
on the critical path.

## One writer per thing — and what invoking this authorises, only this

| Thing | Sole writer |
| --- | --- |
| An item's code, branch, worktree, PR, handoff | its worker |
| Findings and new items filed mid-work | the worker that found them |
| `UNRESOLVED` notes (§ 3) | the coordinator at preflight |
| The answer, in an item's notes, to a question this session asked about that item, and scope the user adds to an item (§ Crediting the user) | the coordinator |
| A design item's answers, build tickets and closing | its design session (`pickup-task` § Design session) |
| `SAVED_QUESTION` notes | the worker, on `WIND_DOWN`, `HIBERNATE` or `RELEASED` (`pickup-task` § Hand off) |
| A dream's ticket edits, the tickets it files, its record | the dream session (`dream` § 4–5) |
| The main checkout, merges, post-landing steps | the coordinator |
| Claims, the dependencies the user approves and the epic goals the user gives at preflight (§ 3), closing a sub-epic once all its children are closed (§ 8), the run state, the coordinator field | the coordinator |

Invoking this authorises only the coordinator's rows, for items in the tree under
the named epic, items the user brings into the run and the kaizen epic's
open tickets (§ Dream), and: filing an item
under the named epic for such work that has none (§ 5), launching workers —
a design session only on the user's yes (§ 3) — and dream sessions (§ Dream),
stopping and removing their sessions (§ Removing a worker's session), and
sending the coordinator's message kinds. Each merge still needs the user's
answer for that PR (§ 7).

Never: merge without that answer, edit code, write in a worker's worktree,
answer a question a worker put to the user (§ 6 `QUESTION`), close the
named epic without asking, remove a session before its checks pass, or stop
or remove the user's own session, its worktree or its branch.

## Asking the user — plain text, then end the turn

Every question this session puts to the user — a preflight check, a landing
approval, a `PLAN_CHANGE` settlement, a deviation, a proposal (§ Crediting
the user), a question § Resume carries — goes as a coordinated run's
question does (`pickup-task` § Asking about a finding), each one standing
alone. Record each in the run state as it is asked. An event arriving before the answer is handled as § 6 says;
the question is not asked again, unless the event makes it moot or changes
it — then the next message to the user withdraws or replaces it by its
letter, and the run state follows.

While the question tool's dialog is open this turn has not ended, so no
watcher exit, worker report or idle notice is read: no idle hand-off, no
`PULL_PING`, no unasked § Hibernate, and one unanswered question stalls the
whole run.

## Crediting the user — their words, then this session's reading

Anything this session writes or sends that credits the user with scope, an
answer or a rule — in an item, an epic, the run state or a message to a
worker — quotes the user's words, then says, as a separate statement, what
this session takes them to ask for. Words that only pick or agree to
something — a letter, a number, "yes" — are quoted with the text they
answer: the option, or the proposal. In an item's notes a credit takes
`pickup-task`'s `OWNER` form, and one found wrong its `CORRECTION`
(`pickup-task` § Reporting to the coordinator).

Whatever those words do not ask for is this session's **proposal**, however
well it fits them; an acceptance check that only tests what they ask for is
part of the reading. Mark a proposal as one and put it to the user; until
they agree, it goes into no item's scope and to no worker. A gap in an item
(§ 3) is never a proposal: it goes into an `UNRESOLVED` note, and the worker
asks.

## The run state — written at every event

The epic is a queue re-read at every event, not a schedule fixed at the
start: workers file new items, a finding rewrites another item's premise, a
dependency appears. State lives in the tracker, the PRs, the session list
and the run state — never only in this conversation — and every replan
re-reads them (§ 1). Anything only this conversation knows is lost at a
resume and may be lost at a compaction: write it here first. After a
compaction summary, re-run § 1 before acting on anything, and restart the
watchers (§ Watchers).

The run state is one record on the named epic, **replaced** (not appended)
after every event that changes it. It says how the run stands now, never how
it got there:

- **Under the fixed headings below**, each used at most once, exactly as
  written, and left out while it has nothing under it. No other heading, and
  no text above the first.
- **One entry per item under a heading, rewritten in place.** An entry is one
  line, `- <key>: <text>`, further lines indented; its key is the item, PR,
  question letter or session it is about, written the same way each time. A
  new head, hold, session or answer replaces the old text; nothing is marked
  as superseded or as outranking other text.
- **An item's entries are deleted** when it lands — its PR stays under
  `## Landed since the last dream` — or leaves the run, unless its heading
  below says it stays longer.
- **An answered question's entry is deleted** once the answer is in the
  item's notes, or where § 3 or § 7.1 records it instead; one about no item,
  once the answer is acted on, or is under `## User instructions` when it
  still binds the run.

**Writing it.** Stage the whole text to a file, then write it in one command,
which writes only when the check passes:

```bash
f=${TMPDIR:-/tmp}/pickup-epic-<epic>-run-state.md
bash <this skill's folder>/scripts/run-state-check.sh "$f" && <the tracker skill's replace operation, from "$f">
```

A fault printed → nothing was written: remove superseded text from the file
and run it again. Never move that text elsewhere to pass, raise the limit or
write around the check. Nothing superseded left and still refused → ask the
user; during a hibernate, remove no further session until a write passes, and
say so in the final message instead of asking.

The headings, each with what goes under it — what exists nowhere else:

- `## User instructions` — the parallel cap, and each standing instruction
  the user gave for this run, until it is met or withdrawn;
- `## Outside the tree` — items in the run from outside the tree, and why;
- `## Kaizen` — the kaizen tickets in the run (§ Dream), on one line that
  `scripts/unnamed-tickets.sh` reads: `KAIZEN: <full ID>, <full ID>…`, or
  `KAIZEN: none`. Each stays on it until it closes;
- `## Other repos` — items whose work is in another repo, each with that
  repo's main checkout, until it lands;
- `## The user's own items` — worked interactively in the user's own session,
  each with that session's worktree. Brought into the run and claimed, held
  and given shared resources like any item, never launched; their PRs land
  through § 7 when the user says so;
- `## Holds` — each with its reason and what lifts it, long-gate holds
  (§ 7 Say what is coming) included;
- `## Shared resources` — each request, grant and pause a project extension
  tracks, until it ends;
- `## Waiting on the user` — workers with a `NEEDS_INPUT` and no later
  `UNBLOCKED`, each with the work its `MOVES:` line names, if any (§ 6 Move
  check), kept until that question is settled. Each `NEEDS_INPUT` adds its
  question to the worker's entry, marked `not posted` until the user is told
  of it (§ 6 Telling the user); until then it does not count as waiting on
  the user for any list, reminder or timer;
- `## Pull waits` — workers with a `PULL_WAIT` and no later `PULL_DONE`, each
  as `pulling — <what>, ETA <time>` from its latest `PULL_WAIT` or
  `PULL_ETA`;
- `## Asked their state` — workers sent `STATE_CHECK` (§ Watchers'
  `background`), each with the pids it was asked about;
- `## Kept warm` — workers awaiting smoke that the user asked to keep warm
  (§ Smoke wait), each as `kept warm — awaiting smoke`. A worker here or in a
  pull wait is **kept warm**: the pull timer pings it and the idle watcher
  never times it;
- `## Questions` — those this session put to the user (§ Asking the user),
  each with its letter, or held back during a hibernate (§ Hibernate), and
  not yet answered; each with its text and its `Checked:` line;
- `## Landing queue` — in order, each PR from its `READY_TO_LAND`, or from a
  `PR_OPEN` that stales others, with that line alone: its
  `REVIEWED:` list, its `STALES:` line, `gate staled` (§ 7.5), the `SMOKE:` steps owed, and the
  approval once given, with the head approved; one stopped at a safe point (§ Hibernate) also
  names the step it stopped at;
- `## Stacks` — those the user chose (§ Stacks): each one's members bottom
  first — item, PR, branch — the items the user named to land in it, each
  unlinked item with the PR it is built on, and `re-opened for <item>` for
  each item the user adds to a closed one (§ Stacks). A restructure
  re-allocates a stack's number, so it is read from any member when needed
  (`gh-stack` § Finding the stack);
- `## Pre-merges` — those sent (§ 7 Pre-merge): each later item, the approved
  PR, and the head sent — or `told the user` for one of the user's own
  items — dropped when that later item lands, on `UNMERGED`, or on a `SYNCED`
  in place of `PREMERGED`;
- `## Winding down` — workers sent `WIND_DOWN`, and those sent `HIBERNATE`,
  each until its session is removed (§ Hand-off) or it is sent `CONTINUE`
  (§ Usage limits);
- `## Hibernated items` — (§ Hand-off) each with its branch, PR, handoff
  phase and what relaunches it: `resume`, `<X> lands` (met once § 1
  counts X satisfied), or for one hibernated idle the event § Watchers names. Idle ones are
  marked `idle`; § 6's fill step says which of them hold a slot under the
  cap;
- `## Stopped sessions` — those a failed removal check stopped (§ Removing a
  worker's session), each with its item, id and worktree, until the user's
  answer settles it;
- `## Run mark` — `WINDING DOWN` from a hibernate's start, and `HIBERNATED`
  in its place once the whole run is hibernated (§ Hibernate);
  `COORDINATION PAUSED` from § Pause coordination until § Resume;
- `## Usage` — `USAGE PAUSE until <time>` from a usage pause's start until
  its reset, `usage high` while the usage watcher runs in its high band, and
  `usage unwatched` once it finds no usage figures to read (§ Watchers);
- `## Landed since the last dream` — the PRs, in landing order (§ Dream);
- `## Dream pause` — `DREAM PAUSE — <its window's PRs>` from a dream's
  launch until its end (§ Dream, **Done**), and each `PLAN_CHANGE` that
  arrived meanwhile, which waits for that end;
- `## Landing in progress` — the PR or stack, and its step;
- `## Post-landing` — one line per repo landed in that has a post-landing
  step: its main checkout, the landed commit the step is owed on, and the
  last commit it finished on, or `none yet`.

## The coordinator field

This session's name — the one workers and every other session message — lives in its own field on the named epic, never in
the run state, so there is one copy to keep current. Set it at kickoff and on
resume. **Ending the run** — at § 8, § Hibernate and § Pause coordination,
and when the user tells this session to stop or abandon the run — is one step before the final
message: stop every watcher and delete the idle watcher's watch file
(§ Watchers), then clear the field. A run finished or abandoned also clears
the run state after it; a hibernated, paused or stopped one keeps it for
§ Resume.

A coordinator killed mid-run cannot clear it, so the field may outlive its
session: a reader never trusts it alone. A session outside the run finds a
live coordinator by listing epics with the field set and confirming the name
in `ListAgents` on a row that is busy, idle or waiting — a stopped session
is not listed, or listed as `offline`. A name missing or offline means no coordinator.
The tracker skill maps all three operations.

**One coordinator per repository.** Two runs would race each other's
landings, and a machine-wide pause reaches only one run's workers. Before
kickoff and before anything § Resume does, find a live coordinator as above.
One that is not this session, whatever epic it runs and even when it shares
this session's name → change nothing: tell the user its name and epics, and
offer to add this epic to that run, which they ask for in that session
(`pickup-epics`, when installed). This session itself, coordinating a run
that lacks the epic → start nothing either, and offer the same here.

## 1. Read the state

- **The run state**, first, then **the coordinator field**.
- **The tree** under the epic, at every depth: status, type, parent and open
  blockers, from the tracker's list view. Parentage comes from the tracker's
  parent field, never from the shape of an ID. Epics are containers and never
  launch. Read an item in full only at its preflight (§ 3). **A blocker whose
  PR the user has approved (§ 7.1) and that has not landed counts as
  satisfied** everywhere this skill ranks, fills or relaunches: its content
  is final, and § Pre-merge carries it into the dependent's branch. A PR
  awaiting smoke (§ Smoke wait) is not approved. **For a design session
  (§ 3), only a landed blocker is satisfied**, and no `PREMERGE` is owed it:
  it measures the default branch.
- **The kaizen epic's open tickets**, at every depth, when the project has a
  `*-dream` extension: load it for the kaizen (continuous-improvement)
  epic's ID. One not yet in the run — left over, or filed since — joins it
  as § Dream's **Done** step 3 says, except while the run state is marked
  `DREAM PAUSE`.
- **Open PRs** naming an item in the tree or the run:
  `gh pr list --state open --json number,title,headRefName,body`. Also
  **merged PRs whose items are still open or whose worker still runs**: a
  landing cut off mid-way — finish it through § 7.4, whose `pr-cleanup`
  takes the already-merged route.
- **Workers**: `claude agents --json`, named `pickup-<item>`; each one listed
  is a **live worker**, except a session the run state lists as stopped
  (§ Removing a worker's session), which is never counted, timed or
  messaged however it is listed.

An item in progress with no worker, no PR and no place on the hibernated or
the user's-own list → ask the user whether it is another session's work or should be released.

## 2. Rank

Among items with no open blocker (§ 1 says which count as satisfied), kaizen
tickets come before every other item (§ Dream, **Done** step 3). Then, and
among themselves:

1. **Unblocks the most** — open items waiting on it, directly or through
   others. Priority alone often ties across a whole epic.
2. **The epic's stated order**, when its description gives one (phases, a
   session order).
3. Priority, then tree order.

## 3. Preflight — per item, at launch time

Read the item in full, with its notes and parent chain — right before it
launches, never earlier: a gap noted for an item five landings away misses
what those landings change.

**Identify gaps; never resolve them.** The worker reads all the code the
item touches; this session reads the item and a little of it, so an option
it researches or recommends rests on less than the worker will see. Never
research options for an item's content, recommend one, or put its content
decisions to the user. A gap is any of:

- an open decision written in the item;
- a conflict between the item and another item, an epic's goals, or an
  owner decision in force;
- a dependency on what an open item delivers (a module, a rule, a file it
  names) that the tracker does not record, and the user chose not to
  record (below);
- a premise that another item's landing has changed.

Write each gap into the item's notes, one note each, starting `UNRESOLVED`:
the open decision quoted, or what conflicts with what with a pointer to
each side — item IDs, files, the owner decision's text — and no proposed
answer. A gap already in an `UNRESOLVED` or `SAVED_QUESTION` note not since
answered or withdrawn is not noted again. Launch it with
` — UNRESOLVED in notes` (§ 5); the worker investigates each and asks the
user itself.

**Run-level checks** — each needs only the run's state:

- **Readiness** — `pickup-task` § 2's outcome, acceptance and bounded
  criteria. Outcome or acceptance fails because the item is not well defined
  → the next check. Any other failure → the item does not launch; § 6's fill
  step names it. An open decision is a gap, not a readiness failure.
- **Design session** — the item needs one when it says so, when its outcome is
  itself a decision, whatever it calls itself, or when the check above sends
  it here. An open decision in an item otherwise ready to build is a gap, as
  above. Never launch one unasked: it works the decisions out with the user
  and cannot run on its own. Ask, naming the item and why it needs one, and
  saying the session will need their time. Hold it meanwhile, its `## Holds`
  entry reading `design session — asked`, then `yes` or `no`:
  - **Yes** → it launches marked as one (§ 5), the yes covering a relaunch
    from its handoff. The decisions it is to settle are its work, not gaps to
    note. It touches no file, so neither the readiness nor the lane check
    applies.
  - **No** → it stays held until the user says otherwise, or the item no
    longer needs one.
- **Unrecorded dependency** — ask whether to record it, naming both items
  and what this one uses from the other, with no recommended option. Read
  both items in full first — through a subagent when there are many.
  Recorded → the item waits on it.
- **Lane** — the files it will touch, from its text and the code it names,
  against every running worker's actual changes (§ Lanes). Overlap → hold it
  until that worker lands, or ask whether to bundle it into that PR. Overlap
  with an approved, unlanded PR holds nothing: § 5 pre-merges it.
- **Outside blocker** — it waits on an item outside the tree → say so once,
  and ask whether to bring that item in.
- **Epic goals** — its parent epic's description states no outcome →
  ask the user for one, once per epic, and write the answer into that
  epic's description: `pr-review` checks every diff against it. A one-line
  outcome, as a holding container has, is enough.

These checks' questions, and which item takes a slot, are the only questions
this session asks at preflight, batched in one message across the items
about to launch (§ Asking the user). Record each answer where the run
reads it: a dependency in the tracker; a goal in the epic and the rest in
the run state, each credited as § Crediting the user says.

## Lanes

One command, run from the main checkout, over open PRs, worktrees and
hibernated items' pushed branches, listed from the run state; a worktree or
branch with an open PR is that PR's lane, its local changes included.
With `n` empty it prints every file two lanes share; with `n=<N>` it prints
each other lane that shares a file with PR N, and those files — the lanes
§ Pre-merge picks its recipients from. Either prints nothing when nothing is shared.

```bash
n=<N, or nothing for every shared file>
git fetch -q origin; t=$(mktemp); T=$(printf '\t')
prs=$(gh pr list --state open --json number,headRefName -q '.[] | "\(.number) \(.headRefName)"')
lane() { awk -v b="${1}" -v d="${2}" 'b!="" && $(2)==b {l="#"$(1)} END {print (l=="" ? d : l)}' <<< "$prs"; }
for pr in $(cut -d' ' -f1 <<< "$prs"); do
  gh pr diff "$pr" --name-only | sed "s|^|#$pr$T|"; done > "$t"
git worktree list --porcelain | sed -n 's/^worktree //p' | tail -n +2 | while IFS= read -r wt; do
  l=$(lane "$(git -C "$wt" branch --show-current)" "${wt##*/}")
  { git -C "$wt" diff --no-renames --name-only origin/<main>...; git -C "$wt" diff --no-renames --name-only HEAD
    git -C "$wt" ls-files --others --exclude-standard; } \
    | sed "s|^|$l$T|"; done >> "$t"
for b in <each hibernated item's branch>; do
  git diff --no-renames --name-only "origin/<main>...origin/$b" | sed "s|^|$(lane "$b" "$b")$T|"; done >> "$t"
sort -u -o "$t" "$t"
if [ -z "$n" ]; then
  awk -F"$T" '{c[$(2)]++; who[$(2)]=who[$(2)]" "$(1)} END {for (f in c) if (c[f]>1) print f":"who[f]}' "$t"
else
  awk -F"$T" -v pr="#$n" 'NR==FNR {if ($(1)==pr) mine[$(2)]=1; next}
    $(1)!=pr && ($(2) in mine) {s[$(1)]=s[$(1)]" "$(2)}
    END {for (l in s) print l":"s[l]}' "$t" "$t"
fi
```

A shared file is a hazard to sequence, not a conflict to predict: lanes are
measured from real diffs as workers push, and a merge conflict is reported
only when git reports one. A lane the run state lists as holding an
unlanded pre-merge shows that PR's files as its own: take its files from
`git diff --no-renames --name-only <the pre-merged head>...origin/<its
branch>` instead. The worktree
and branch lines of a stack member, or of an unlinked item (§ Stacks), show
every PR below it as its own the same way: take
them from `origin/<its base branch>...` in place of `origin/<main>...`.

## 4. Kickoff

Check for another coordinator (§ The coordinator field). None → read the
state and rank, then show the user: the first items to launch with
their preflight questions, any outside blockers, and the parallel cap
(default 5; the user's attention is the limit). Start on their answer:
check again, then set the coordinator field before anything else.

## 5. Launch

New worktrees are seeded from the main checkout, so a launch waits only while
a post-landing step is running and rewriting what they are seeded from, or the
installed skills they load — never on a landing in progress, and never for
main to catch up with an approved PR. A main checkout any number of landings
behind seeds a worktree whose seeding detects the stale artifacts; a project
extension whose seeding cannot narrows this. Claim the item and, from the main
checkout's root:

```bash
claude --bg -n pickup-<item> --permission-mode <this session's mode> \
  "/pickup-task <item> — coordinated by \"<this session's name>\""
```

Every session this skill launches runs this command, except a dream's
(§ Dream) — never a freeform prompt, which gets none of `pickup-task`'s review,
triage, messages or landing flow. Work with no item, such as a change in
another repo, gets one first: file it in the named epic's tree, under the
parent the tracker skill's filing rule gives, shovel-ready by `pickup-task`
§ 2, its scope credited as § Crediting the user says, and launch it by that ID.
An item whose work is in another repo launches from that repo's main checkout
with ` — tracker in <this repo's main checkout>` appended to its prompt; every
git and `gh` step for it — lanes, review check, landing — runs from that
checkout, and its landing is followed by that repo's own post-landing step in
place of this project's: the one its `*-pr-cleanup` extension names
(`pr-cleanup` § Landing a PR says where to find it), or none when it has no
such extension. A design session (§ 3) gets ` — design session` appended after
any ` — tracker in` suffix. An item preflight wrote an `UNRESOLVED` note on gets
` — UNRESOLVED in notes` appended after any ` — tracker in`, ` — design session`
and ` — stacked on` suffixes (§ Stacks) and before ` — resume from handoff`.

A hibernated item (§ Hand-off) keeps its claim and was preflighted at its
first launch: relaunch it with ` — resume from handoff` appended to that
prompt, and check only its lane, from its pushed branch. Its ` — stacked on`
suffix is the one the run state's stack entry gives now, not the first
launch's. Its ` — design session` suffix stays when its handoff's `PR:` line
says it is one.

Right after any launch, send the worker `PREMERGE` for each approved,
unlanded PR § 7 Pre-merge owes it and does not withhold, whose head it does
not already hold, so it starts on the approved content, and `UNMERGE`
for each pre-merge the run state lists for it whose PR has left the run.

`ListAgents` prints this session's name; quote it exactly, since names
contain spaces. A different permission mode holds every message between the
two sessions for approval. Then `SendMessage` to `pickup-<item>` with
`notify_when_idle: true` and no message, once per worker: an idle notice is a
fallback for a worker that stops without reporting, never a status feed, so
re-subscribe to a busy worker only for a question it is about to post (§ 6
Telling the user). Message workers by name: `ListAgents` shows a different
ID for a session than `claude agents` does.

## 6. React — replan on every event

On every report, idle notice, landing or user answer: § 1 again, then the
table below. While the run state is marked `DREAM PAUSE`, a `PLAN_CHANGE` is
only recorded there, for the dream's end (§ Dream, **Paused**); every other
row is acted on as written.

| Event | Coordinator |
| --- | --- |
| `PR_OPEN` | lanes now use that PR's diff; a `STALES:` line other than `none` goes under `## Landing queue` until its `READY_TO_LAND` replaces it |
| `NEEDS_INPUT` | record "waiting on the user", this question marked `not posted`; hold launches that would overlap it; then Telling the user, below. With a `MOVES:` line, the move check below comes first |
| `UNBLOCKED` | clear the question it settles from that worker's "waiting on the user": where its message does not say which, the one the user was told of, else the one marked `not posted` |
| `QUESTION` | answer what the run's state answers (lanes, who owns what, order) by `SendMessage`; anything else → tell the worker to ask the user, even when a written rule seems to settle it |
| `NOTE` | read; act only if it changes the run state |
| `PULL_WAIT` | record the pull wait; a queued long gate → § 7 Say what is coming |
| `PULL_ETA` | update that worker's ETA in the run state — an `— awaiting smoke` reply changes nothing; ignored once the worker is no longer kept warm |
| `PULL_DONE` | clear the pull wait |
| `IDLE` | nothing changes |
| `FILED` | the new items are in the tree; rank them with the rest. The worker's item now waits on one → the park row below |
| `PLAN_CHANGE` | hold every item downstream of the affected ones, and their lane-mates, anywhere in the tree; tell the user; launch none until the user settles it and it is written into the items |
| `READY_TO_LAND` | § 7.1 now; on approval, queue it. A `SMOKE:` line listing steps → awaiting smoke (§ Smoke wait) |
| A report that the item now waits on another item, X, to land | X's PR unlanded and satisfied under § 1 → § Pre-merge sends it X's head instead. Otherwise park it: § Hand-off with `HIBERNATE <item> — parked on <X>` |
| `ABANDONED` | § Hand-off with `RELEASED <item>`; tell the user, naming any PR it left open |
| `DESIGN_DONE` | remove its session (§ Removing a worker's session) with § Hand-off's `branch: none` gate, delete the item's run-state entries, and rank the tickets it filed and changed with the rest. A changed item a live worker holds → `NOTE <item> — a design session changed this item: <what its CHANGED: line says>`; one hibernated with its PR open → tell the user what changed in it |
| `STANDING` | bring the worker's run-state entries to what it says, then act, by its own row and under any `DREAM PAUSE`, on each report it carries that the run state does not show handled at that head |
| `WOUND_DOWN` | its detail names a question held back → the item's landing needs the user (§ Hibernate) |
| `HIBERNATED` | § Hand-off, steps 2–3 |
| `DREAM_DONE`, from the dream's session | § Dream, **Done** |
| Idle notice from a worker with a question marked `not posted` | Telling the user, below |
| Any other idle notice with no report | ask the user to look at that worker |
| A watcher exits printing | § Watchers |

**Move check** — a `NEEDS_INPUT` whose `MOVES:` line names another item's
work. Look for the same work, under any ticket ID, in every item of the run
that is live, hibernated or the user's own, except the asking one and those
the line already names: its description, its notes (an `OWNER` answer that
moved the work there), its PR's diff, and the `MOVES:` work § The run state
lists for it. A subagent does the reading, so notes and diffs stay out of
this context: its brief gives the `MOVES:` line, those items with their PRs,
and the pending `MOVES:` work; it reads a PR's file list first, then only the
hunks of files the work would touch, and returns `clear`, or each holder and
where it has the work. One check at a time, the next only once this one is
answered and recorded: two at once would each miss the other's request. On
its return, reply:

- **None has it** → the `NEEDS_INPUT` row, the run state's entry naming the
  work, with `MOVE_CHECK <item> — clear` as the message that subscribes.
- **One has it, or has asked for it and is not answered** → `MOVE_CHECK
  <item> — held by <X>: <where X has it>`, and nothing to the user or in
  the run state.

**Telling the user of a worker's question** — once it is there to read, never
on the `NEEDS_INPUT` itself, which the worker sends before it posts the
question and ends its turn. On the `NEEDS_INPUT`, `SendMessage` to the worker
with `notify_when_idle: true` and no message, or the move check's
`MOVE_CHECK`; one already idle sends its notice at once. Then:

- **Its idle notice arrives**, or a § 1 finds it listed `waiting` in `claude
  agents --json` — its question is in the question tool's dialog, which holds
  the turn open, so no notice comes → tell the user only that `pickup-<item>`
  needs them, never a summary of its question, which they read in the
  worker's session. Add context only when it is cross-worker: lanes, order,
  another worker's state. Drop its `not posted`; from then until the question
  is settled, each message to the user lists the worker as waiting on them.
- **`UNBLOCKED` clears it first** → with no other question marked `not
  posted`, nothing is left to tell, and the notice, when it comes, changes
  nothing.
- **Its `WOUND_DOWN` says `question: held back`** → the notice tells
  nothing: the worker's next `NEEDS_INPUT`, or its handoff (§ Hand-off step
  3), does.
- **The notice says the subscription expired** → subscribe again. **That the
  worker exited** → ask the user to look at it.

Report to the user only what changes what they do next: a question, a
landing to approve, a hold, a deviation, a free slot left empty. Never
restate a worker's report. Never report a usage figure: the user reads it
live in their status line. Never report that a watcher or timer expired —
only what its exit sets off: a reminder, a hand-off, a pause, a hibernate,
a resume.

**Then the dream start check** (§ Dream): a dream that starts marks
`DREAM PAUSE`, which limits the fill step below.

**Then fill free slots — never silently.** While the run state is marked
`WINDING DOWN` or `USAGE PAUSE`, this step launches nothing and reports nothing
(§ Hibernate step 1); while it is marked `DREAM PAUSE`, it relaunches
only the hibernated items § Dream's **Paused** allows, as below, and reports
nothing. Otherwise, a live worker or an idle-hibernated item
holds a slot under the cap while it drives its own work — implementing,
review, triage and fixes, a pull or build it runs, a question it waits on
mid-work — until it is awaiting smoke or its PR is approved (§ 7.1). From
then until it lands its pace is the user's, and it holds none, whatever it
still owes: a smoke's fix, a `LANDING_FIX`, a `SYNC` whose conflict goes to
the user. A slot is free while the items
holding one number fewer than the cap. Fill it: first kaizen tickets
(§ Dream), then hibernated items
whose relaunch event has happened, then rank, preflight, launch. A slot still free with nothing launching → tell the user each
candidate and why it cannot start: blocked by X, not ready or held for a
design session (§ 3), a lane hold, parked on X. Nothing in the tree
launchable → also propose the items outside it that would unblock it, for the user to bring in. Every slot held
by an idle-hibernated item → name each and what relaunches it. That report
is the fill step's result: an event that ends with a slot free or held that
way, no launch and no report has skipped the step —
unless the report would repeat the last one word for word. Nothing launched
and no live worker left → check § Hibernate's unasked start.

## 7. Land — one at a time

Every landing moves the default branch, and the next PR must sync onto it;
version files and lockfiles conflict between any two PRs that both bump them.

**Queue order.** Place each PR at its approval. The user's order, a
pre-merge (step 2) and a stack bind first, then what unblocks the most
(§ 2). Between PRs still level, by their `STALES:` lines (`pickup-task`
§ Long gates) and `gate staled` marks:

- one whose last long gate still counts, and would not once another lands,
  goes before that other;
- one that stales others goes directly before the PRs that must redo that
  gate anyway, and § Pre-merge sends them its head, so each redoes it once.

1. **Ask at `READY_TO_LAND`**, not at the head of the queue — the approval is
   then ready when its turn comes. First check the review covers the PR
   head, from the main checkout:

   ```bash
   git fetch -q origin pull/<N>/head
   r=<the REVIEWED sha>; h=<the PR's headRefOid>
   git merge-base --is-ancestor "$r" "$h" || echo "$r is not an ancestor of $h"
   git log --first-parent --format=%H "$r..$h"
   ```

   An ancestor line, or a printed sha that no commit listed under
   `REVIEWED:` is a prefix of → tell the worker to run `pickup-task` § 4 and
   § 5 again, and ask nothing yet.

   **Then the trial merge**, when the `*-pickup-epic` extension of the repo
   the PR is in names whole-tree checks for it — ones that need no build and
   finish in seconds; none named → no trial. Two PRs can each pass such a
   check and fail it together. From that repo's main checkout, `<M>` being
   each approved, unlanded PR of the same repo that § Queue order puts ahead
   of this one, in landing order, and `<head>:<squash>` each landed
   pre-merged head of this PR and of each `<M>` (step 2), fetched too:

   ```bash
   git fetch -q origin && git fetch -q origin pull/<M>/head...
   bash <pickup-task's folder>/scripts/trial-merge.sh <h> <head>:<squash>... origin/<main> <each M's headRefOid>... -- <the check command>
   ```

   - Exit 1 → ask nothing yet: `LANDING_FIX #N failed trial merge`, with that
     command and its output. The worker's next `READY_TO_LAND` runs this step
     again. For one of the user's own items, tell the user instead.
   - Exit 3 → it fails without this PR too, so the PRs ahead own it at their
     `SYNC`: no `LANDING_FIX`, and the question says so, with the output.
   - `not checked: <file>` → a conflict left that file out: the question
     names it as not checked.
   - Exit 2 → the question says the trial did not run, and why.

   Never repeat it because a PR ahead moved or a new one was approved ahead:
   the gates at `SYNC` cover that.

   **Recording the approval is one step**: write it into the run state,
   then run § Pre-merge for that PR, which sends or withholds each
   `PREMERGE`, before anything else.

   Ask in the shape § Asking the user gives. When the report's `SMOKE:`
   line lists steps, quote them and offer only "smoked, land it", "not yet —
   keep it warm" and "not yet" as the options: never a plain "land it" while a manual smoke is
   owed. A post-merge check filed as an item (`pickup-task` § 3) is
   not owed before the merge: offer "land it", and name that item. The
   answer ends a smoke wait, or keeps it: § Smoke wait.
2. **Pre-merged PRs first.** For each PR M the run state lists as
   pre-merged into this lane, `[ "$(gh pr view <M> --json state -q .state)"
   = MERGED ] || echo "#<M> not merged"`. Any output → the lane waits
   behind M in the queue.

   **Sync only if behind.** `git fetch origin`, then `git -C <worktree>
   rev-list --count HEAD..origin/<main>`. Zero → go to step 3. Otherwise
   `SYNC #N` to its worker — `SYNC #N base <head>:<squash>...` when a PR pre-merged
   into it has landed since, with every one of the lane's landed pre-merged
   heads (`pickup-task` § Messages from the coordinator defines them and the
   pair each is sent as) — and wait for `SYNCED #N`, then add the PR's new `headRefOid`, the
   sync merge, to the lane's `REVIEWED:` list. For one of the user's own
   items, tell the user it is behind instead, and add the sync merge once
   they report it pushed.

   A hibernated item has no session: count with `git rev-list --count
   origin/<branch>..origin/<main>`. Zero → step 3. Otherwise relaunch it
   (§ 5), then `SYNC`. A `LANDING_FIX` for it: relaunch it, then
   `LANDING_FIX`.
3. **Arm the merge here, never in the subagent** — this session holds the
   user's approval and the review check. A stack, which cannot be armed,
   pins its heads here instead (§ Stacks). From the main checkout, re-run
   step 1's review check with `h` the PR's current `headRefOid`; it fails → as in
   step 1. Then `pr-cleanup` § Review threads' checks — a thread line → arm
   nothing; `LANDING_FIX #N <threads>` as for step 4's failed check; the
   branch rule not `true` → ask the user, as for any deviation. Then its
   § The signature trap's check and § Merge's stack check and
   `mergeStateStatus` table, with this one command in place of its merge,
   for `CLEAN` and `BLOCKED` alike; every other row as the table says,
   except `BEHIND` / `DIRTY` → back to step 2:

   ```bash
   gh pr merge <N> --squash --auto --match-head-commit <h>
   ```

   GitHub merges once the required checks pass, at once if they already
   have; never wait on CI here. Any `pr-cleanup` deviation, the re-sign
   included (it would write the worker's branch), or a refused command →
   ask the user.
4. **Land through a subagent**, so the merge wait and the cleanup stay out
   of this context. Spawn a fresh agent on Sonnet (`model: "sonnet"` on
   the Agent call), never a fork, which ignores `model`. Its brief: run
   `pr-cleanup` for #N from the main checkout; auto-merge is armed at `<h>`;
   worker `pickup-<item>` (its short id from `claude agents --json`) owns
   the worktree — for one of the user's own items, the user's session does;
   never run `gh pr merge` except to disarm; skip the project extension's
   post-landing step (the coordinator runs it after the landing, step 5).
   In order:
   1. `pr-cleanup`'s route for a caller-armed merge, its watch run in the
      foreground — never through `Monitor` or `run_in_background`, whose
      exit does not wake a subagent that has returned: `PR_WATCH_SECONDS=540`
      on each Bash call with `timeout: 600000`, re-run on exit 3 (budget
      spent, nothing terminal) until it prints what ended it. Every call
      also carries `PR_WATCH_LIMIT=1800` and `PR_WATCH_SINCE=<date +%s>`,
      taken before the first call and again after `RESUME`, so a watch
      stuck pending ends as a deviation.
   2. § Close the tickets.
   3. Remove the session: § Removing a worker's session, copied into the
      brief, with § Worktree, branches, main's three landing checks as its
      gate. A failed check → stop and return it.
   4. From the main checkout: `git fetch --prune`, `git pull --ff-only` on
      `<main>`, and `gh repo view --json deleteBranchOnMerge -q
      .deleteBranchOnMerge` — `false` → report the remote branch left
      behind. `claude rm` already deleted the local branch.
   5. Return `merged`, `LANDING_FIX <failed checks | unresolved threads>`,
      the check that failed, the deviation `pr-cleanup` stopped on, or,
      after `HOLD`, the step it stopped at — nothing else, so never while
      the PR is open and none of them holds.

   **Hold.** The brief also gives the subagent its reply to the
   coordinator's `HOLD` and `RESUME`: on `HOLD`, finish the current command,
   then run nothing local — gates, builds, tests, worktree or session removal
   — until `RESUME`; a merge already armed on the host may complete, and a
   stack's `gh stack merge` not yet issued waits for `RESUME`, then for a
   fresh `STACK GREEN` from the watch run again; return the step it
   stopped at (sub-step 5). A message reaches the subagent only between
   its tool calls, so `HOLD` takes effect up to one call late — one merge
   wait of at most ten minutes. That wait polls the host and is not local
   work. A project extension maps its own pauses onto this.

   A failed or cancelled check, or an unresolved review thread (the subagent
   has disarmed the merge) → `LANDING_FIX #N <them>` to the worker, and
   the PR goes to the back of the queue, and every lane holding a pre-merge
   of it goes back behind it.

   One of the user's own items, or a hibernated item: skip sub-step 3.
   Landing
   never stops or removes the user's session, its worktree or its branch.

   A landing subagent's return that is none its brief's sub-step 5 lists
   (a stack's adds the watch's exits, § Stacks' Landing step 3) is a
   landing still in progress, never a finished one: resume it as a landing
   cut off, where a resume at step 4 briefs a fresh landing subagent.
   A landing cut off resumes at step 5 when the session is gone from
   `claude agents --json --all` and its worktree is gone — `claude rm` ran;
   otherwise at step 4 when the PR is merged or its `autoMergeRequest` is
   set, or a stack's landing subagent is running; otherwise at step 3.
5. **Update the run state**, the PR joining the landings since the last dream,
   each queued PR its `STALES:` line covers marked `gate staled` until that
   PR's next `SYNCED` or `PREMERGED`, its items' entries deleted, and in the
   same write the landed commit owed under `## Post-landing`; start the
   post-landing step of the repo the PR landed in (§ 5), from that repo's main
   checkout on its new main, with `run_in_background`, so its exit re-invokes
   this session, then § 1. One still queued is stopped when a landing in the
   same repo is waiting behind it and that landing's own run will cover it;
   start it again if that landing does not go through. Exit 0 → record the
   commit as finished there. Launches wait only while it runs (§ 5); a
   non-zero exit is a deviation unless this session stopped it. Run it without
   a pipe on its output, or with `set -o pipefail`: a pipe into `tail` reports
   `tail`'s exit code, not the build's.

**Pre-merge.** Once the user approves a PR at step 1, its content is final;
its head moves only by `SYNC` merges, `PREMERGE` merges, `UNMERGE`
reverts and `LANDING_FIX` fixes. Every other worker's lane that lands after
#N — later in the landing queue or not yet in it, at any stage from
implementing to approved — gets `PREMERGE #N <head>`, the head from
`gh pr view <N> --json headRefOid`, when it is **owed** one: § Lanes'
command with `n=<N>` lists it, its item waits on #N's item (§ 1), or
its last long gate is one #N's `STALES:` line makes it redo and § Queue
order puts it after #N for that. Its worker merges that head
in at its next commit boundary while #N's CI and merge wait run, so
conflict resolution leaves the critical path. #N lands as a squash, which
git does not see as the commits the lane merged, so that lane's later
`SYNC` names #N's final head and squash among its landed pre-merged heads (step 2),
and the earlier resolution stands.

**Withhold it until `SYNCED #N`** when #N is next to land and behind its
base, so step 2 is about to sync it or has: sent earlier, it would be sent
again whenever that sync is not a clean merge. A worker that has not made its first edit gets it at
once.

A move of #N's head from a lane's held `<old>` is **sync-only** when, after
one `git fetch origin` per § 1,
`bash <pickup-task's folder>/scripts/sync-only.sh <old> <head> origin/<main>`
exits 0, which #N's clean `SYNC` merges pass, folding in landed
pre-merged heads when a plain merge reproduces the fold. Any other commit —
a `PREMERGE` merge, an `UNMERGE` revert, or a `SYNC #N base` fold whose
parents a plain merge conflicts on — fails it, and so does any other exit:
the lane holding `<old>` is sent `PREMERGE #N <head>` as below.

- Skip a lane whose run-state entry already has the head — sent, or `told
  the user` — or an earlier one the head moved from by a sync-only move
  (`sync-only.sh` exits 0: a clean merge carries only main's changes, which
  the lane folds in at its own `SYNC`), or that is not owed it. A member
  above #N in #N's stack gets `SYNC` instead (§ Stacks). Skip the file-sharing lanes all when #N has no CI or merge
  wait ahead; a lane owed it for any other reason gets it until #N has
  merged.
- Record each one sent in the run state, and on `PREMERGED #N <head> <merge
  sha>` add the merge commit to that lane's `REVIEWED:` list. `SYNCED #<lane>
  <new head> (PREMERGE #N)` in its place means #N had landed before the
  worker acted, and it synced instead: add the reply's new head to that
  lane's `REVIEWED:` list and drop the pre-merge entry.
- At every § 1, run this procedure again for each unlanded approved PR, at
  its current `headRefOid`; the skip rule above picks the lanes. That
  catches a pre-merge missed or withheld, a lane owed one since, and a head
  move `sync-only.sh` does not pass.
- If #N leaves the run unlanded — released (§ Hand-off) — send `UNMERGE #N`
  to each lane holding it, and drop those entries on `UNMERGED #N`. A lane
  whose item waits on #N's item then waits on an unapproved blocker:
  § Hand-off with `HIBERNATE <item> — parked on <#N's item>`.
- A hibernated lane, or one awaiting smoke: send nothing, so the worktree
  under the user's smoke does not move; § 5 sends what it is owed on
  relaunch, and § 1 after the user's § 7.1 answer.
  For one of the user's own items, tell the user instead, and record `told
  the user` for that head.

**Say what is coming.** When an approval or a landing will shortly send a
head — a `PREMERGE` withheld for `SYNCED`, a `SYNC` at the lane's landing
turn — to a worker whose `PULL_WAIT` says its long gate is queued, send `NOTE
<item> — hold your long gate: <#N's head | a SYNC> is coming` and record the
hold. The head lifts it. At every § 1, and when a usage
pause or a project extension's pause starts, send `NOTE <item> — release your long gate` for each hold whose head is no
longer about to be sent.

## Stacks — a dependent chain landed as one

A chain of items lands as a GitHub stack only when the user chooses it; the
run state records the stack and the items they named to land in it. The
`gh-stack` skill carries `gh stack`'s mechanics — load it, or stop and ask
before any stack step when it is not installed. Everything else in this
skill holds, except:

- **Launch.** A member launches with ` — stacked on #<M>` after any
  ` — tracker in` suffix, `#<M>` being the member directly below it — the
  stack's top at launch, or the PR it starts from. The worker builds on #M's
  branch and links its PR above #M (`pickup-task` § The launch prompt).
- **A closed stack takes no new member.** A stack is **closed** while every
  open member is approved and its run-state entry has no `re-opened for`.
  An item the user named for it that has no linked
  PR yet does not hold it open: at the closing, tell the user which items it
  leaves out. It re-opens only when a member's approval is withdrawn, or
  when the user insists that it wait for an item, at the closing, later or
  in advance: warn them which approved PRs will wait for that item, and
  record `re-opened for <item>`, dropped once that item's PR is linked or
  the item leaves the run. Naming an item for the stack is not insisting. A
  re-opened stack leaves the landing queue. A PR whose linking crossed the
  closing is no addition: its worker unstacks the stack and links the
  approved members again without it (the `gh-stack` skill), and it is an
  unlinked item from then on.
- **Building on a closed stack.** The item launches, or relaunches with no
  PR open, with ` — stacked on #<M>, unlinked`, `#<M>` being the stack's top
  or the highest unlinked PR already on it: its PR is based on #M's branch
  and joins no stack. A worker already launched as a member, its PR not
  linked when the stack closes, gets `NOTE <item> — the stack closed: leave
  your PR unlinked`. Record every unlanded PR below an unlinked item as pre-merged
  into it, at the head its branch contains: § 7.2 then lands it after them,
  and § Pre-merge sends it their later heads. Once every PR below
  the lowest unlinked one has landed: that one approved → it lands alone,
  and this step runs again once it has. Not approved → it is the bottom of a
  new stack, which items join as members: `SYNC` it, which also moves its
  base to `<main>`, then for each unlinked PR already above
  it, bottom up, send `NOTE <item> — link your PR above #<M>` and drop its
  pre-merge entries for the new stack's members.
- **No pre-merge inside a stack.** A member is built on every member below
  it. In place of `PREMERGE`, § Pre-merge's procedure for an approved
  member #N sends `SYNC #<member>` to each member above it whose branch
  lacks #N's head (`git merge-base --is-ancestor <head> origin/<its
  branch>` fails), bottom up, each once the one below replied `SYNCED` or
  was skipped; each new head joins that member's `REVIEWED:` list. Skip a
  member when `sync-only.sh` passes from its newest #N commit (`git
  merge-base origin/<#N's branch> origin/<its branch>`) to #N's head, with
  `origin/<#N's base branch>` as the main ref, for § Pre-merge's reason.
  Lanes outside the stack get `PREMERGE` as usual.
- **Approval.** Each member is asked at its `READY_TO_LAND` (§ 7.1) and
  held. A stack lands whole: it takes one place in the landing queue as soon
  as it is closed, and lands every open member; none lands alone.
- **Landing**, in place of § 7.2–7.4; a § 7 reference to its steps 2, 3
  and 4 means this landing's steps 1, 2 and 3:
  1. § 7.2 for each member, bottom up — its pre-merged PRs first, then
     `SYNC` when behind its base (`git rev-list --count
     origin/<branch>..origin/<base branch>`), waiting for `SYNCED` before
     the member above, since each merges the branch below.
  2. Pin the heads. From the main checkout, for each member at its current
     `headRefOid`: § 7.1's review check, and § 7.3's `pr-cleanup` checks
     with the stack check naming this stack. A failure → as in § 7.3, for
     that member. Then `pr-cleanup`'s `scripts/stack-pins.sh` with every
     member's `<N>=<head>`, bottom first: a difference other than a moved
     head — an open member not named or not approved — is a deviation.
  3. The landing subagent, briefed as § 7.4 with these changes: run
     `pr-cleanup` for "a stack lands at pinned heads `<N>=<sha>`…",
     bottom first, with the heads pinned in step 2; it issues `gh stack
     merge` itself, and only on the watch's `STACK GREEN`; sub-steps 2–3
     run for every member. It returns as sub-step 5 says, with the
     watch's exit in place of `LANDING_FIX` — a moved head → back to step
     1; a failed check, a required check never reported (`missing
     checks`: a member linked after it opened has no run on its head) or
     a thread → `LANDING_FIX` to that member's worker, and the stack goes
     to the back of the queue.
  4. § 7.5 once, for the whole stack.

## 8. Finish

When every item under the epic and every other item in the run is closed,
and the run state is not marked `DREAM PAUSE`, since the dream's tickets join
the run at its end: close each sub-epic whose children
are all closed, bottom up, never the kaizen epic, which stands open between
dreams, and ask before closing the named epic (it may be
standing open on purpose). Report: landed PRs → items · items still open, and
why (held, outside blocker, abandoned) · items filed during the run. Then
end the run (§ The coordinator field).

## Dream — a step back every 10 landings

Only when the `dream` skill is installed; without it the run keeps no
landings list and launches none. A dream starts at § 6's dream
start check once it finds ten or more PRs on the run state's list of landings since the
last dream, no post-landing step running, and none
of `WINDING DOWN`, `USAGE PAUSE`, `HIBERNATED` and `DREAM
PAUSE` marked. A stack's members count one each.

1. Mark the run state `DREAM PAUSE — <the listed PRs>` and empty the
   list: the next window starts after this one.
2. From the main checkout:

   ```bash
   claude --bg -n dream-<epic> --permission-mode <this session's mode> \
     "/dream <the listed PRs> — coordinated by \"<this session's name>\""
   ```

   Steps 1 and 2 write each PR in the form `dream` § 1 takes, as read from
   the main checkout: a bare number there is that repo's PR.

3. Tell the user the dream is ready in `dream-<epic>`, and to finish it
   there: that session tells this one. Until then no new item launches and no
   plan change is acted on, while landings, their approval questions and the
   running workers carry on.

**Paused.** A dream changes tickets: which exist, what they ask for, their
order. So two things wait for its end: launching any item but a hibernated
one, and acting on a `PLAN_CHANGE`, recorded under `## Dream pause`. A
hibernated item that a recorded `PLAN_CHANGE` would hold (§ 6's row) waits
too, unless its landing needs the relaunch (§ 7.2).
Everything else carries on: approval questions, `SYNC`, `PREMERGE`, merges,
the post-landing step, answers to a worker's `QUESTION`, shared resources,
relaunching every other hibernated item, the watchers. A PR landed meanwhile joins the
list step 1 emptied, and counts towards the next dream. The idle watcher
never times `dream-<epic>`: the user's attention, not a cache, paces it.

**Done** — on `DREAM_DONE` (`dream` § 6 gives its form) from `dream-<epic>`,
the session this one launched, or on the user saying so or relaying that
message in this session. From any other session → ask the user whether the
dream is done. With no `DREAM PAUSE` marked, it changes nothing.

1. Read the dream record on the kaizen epic the project's `*-dream`
   extension names; load it if installed. No extension, a record whose
   window is not this pause's, or one still marked `(in progress)` → the
   message is not enough: ask the user to confirm its `OWNER:`, `FILED:`,
   `CHANGED:` and `RUN STATE:` lines, quoted. With no message, ask which
   tickets the dream filed and wrote.
2. Remove `dream-<epic>` (§ Removing a worker's session): the check runs on
   its worktree if `git worktree list` shows one. With none, skip the check:
   `claude rm` removes only the session, and the main checkout stays.
3. Bring every open ticket under the kaizen epic into the run, a deferred
   one excepted, whichever dream filed it, without asking the user: an item from outside the tree,
   and one whose work is in another repo with that repo's main checkout
   (§ The run state). They launch ahead of every other item, whatever their
   priority; those sharing files go one after another, the next as soon as
   the one before lands. With no kaizen epic, the same for each ticket this
   dream filed.
4. For each ticket it wrote that a live worker holds: `NOTE <item> — the
   dream changed this item: <what the record says>`. One whose PR landed
   during the pause, or whose item is hibernated with its PR open → tell the user what the dream changed in it.
5. Write the run state, corrected by each `run state` entry of the record —
   with no kaizen epic, each `RUN STATE:` line of the message — the user's
   words it quotes credited as § Crediting the user says. Then
   check its `KAIZEN:` line names every open kaizen ticket: the tracker's
   ticket export (`dream` § 2) in a temp file, and the run state read back
   from the tracker on stdin of

   ```bash
   bash <this skill's folder>/scripts/unnamed-tickets.sh <export> <kaizen epic>
   ```

   A ticket printed → step 3 for it, and check again; a failure printed →
   ask the user. Nothing printed, or no kaizen epic to check → clear
   `DREAM PAUSE`, act on each recorded `PLAN_CHANGE`, then § 1.

**Hibernated while paused**, by request or a usage limit: § Hibernate step 2
also removes `dream-<epic>` (§ Removing a worker's session), and the run
state keeps `DREAM PAUSE`. § Resume then reads the record: written for this
window and not marked `(in progress)` → **Done** from its step 3; otherwise
relaunch the dream over the same window (step 2 above), which carries on
from an in-progress record (`dream` § 5), and tell the user (step 3).

## Watchers — idle workers, open questions, pull waits and usage

Background shells, each started with `run_in_background` so its exit
re-invokes this session and costs no turn before it. Each script opens with
these lines, `<watcher>` being `idle`, `remind`, `pull`, `usage`, `reset` or
`successor`:

```bash
p=${TMPDIR:-/tmp}/pickup-epic-<epic>-<watcher>.pid; echo $$ > "$p"
mine() { [ "$(cat "$p" 2>/dev/null)" = "$$" ]; }
trap 'mine && rm -f "$p"' EXIT
```

A watcher exits silently within a minute once its file holds another pid or
none, so starting one retires the one before and removing the file stops
it; every exit frees a file still its own. Only an exit that prints is an
event. `watcher:` printed → tell the user; the watcher cannot see.

At every § 1, match each to its condition — the idle watcher runs while this
run has a live worker; the reminder timer while the run state lists a worker
waiting on the user or kept warm awaiting smoke, or a question this session
asked and the user has not answered, and the user has written in this session since the last reminder; the pull timer while it lists a worker kept warm; the usage
watcher while the run state is marked none of `WINDING DOWN`, `USAGE PAUSE`,
`HIBERNATED` and `usage unwatched`, in the band it names; the reset timer while it is marked
`USAGE PAUSE`. Should run with no pid file → start it; should not → remove the
file. After a compaction and at § Resume, start each that should run even
with a pid file: a shell that died leaves one behind. A pull timer started
that way first sends `PULL_PING` to each worker kept warm, since the
restart resets its count while the worker's cache clock runs on.

**Idle watcher.** Hands a worker off at `limit` seconds idle, inside the
prompt cache's one-hour lifetime (§ Hibernate gives the cost). Idle time,
from `scripts/idle-age.sh`, is the age of the last `assistant` entry in the
worker's transcript from a model call — the user typing in its session
included, which is what refreshes the cache; never one Claude Code writes
itself, model `<synthetic>`. Never the file's modification time: non-model
lines land there too, this session's own idle-notice subscription among
them, and reset it with the cache still ageing. `claude agents --json`
carries no idle timestamp. A transcript with no `assistant` entry takes the
`no transcript` path. The watcher reads a file this session rewrites with
every run-state write: one line per live worker of this run — `<item> warm`
while it is kept warm, even one also waiting on the user and one asked its
state; otherwise `<item> asked <pids>` once asked its state; otherwise
`<item>`. Left out: the item landing now, a worker owed a reply to `SYNC`,
`PREMERGE`, `UNMERGE`, `LANDING_FIX` or `BACK`, one sent `HIBERNATE`, one already
reported with no transcript.

```bash
w=${p%.pid}.watch; limit=3300; missing=' '
while sleep 60; do
  mine || exit 0
  [ -f "$w" ] || { echo "watcher: $w missing"; exit 1; }
  a=$(claude agents --json) || { echo "watcher: claude agents failed"; exit 1; }
  rows=$(jq -r '.[] | select(.status == "idle") | "\(.name // "") \(.sessionId) \(.pid // "")"' <<< "$a") \
    || { echo "watcher: jq failed"; exit 1; }
  out=''; was=$missing; missing=' '
  while read -r name sid pid; do
    case "$name" in pickup-*) ;; *) continue ;; esac
    read -r mark asked < <(awk -v i="${name#pickup-}" '$(1) == i {print ($(2) == "" ? "watch" : $(2)), $(3)}' "$w")
    case "$mark" in watch | asked)
      shells=$([ -z "$pid" ] || bash <this skill's folder>/scripts/new-shells.sh "$pid" "$asked")
      [ -z "$shells" ] || { out="$out$name background $shells"$'\n'; continue; } ;;
    esac
    case "$mark" in
      watch | asked)
        age=$(bash <this skill's folder>/scripts/idle-age.sh "$sid")
        if [ -z "$age" ]; then
          case "$was" in *" $name "*) out="$out$name no transcript"$'\n' ;; *) missing="$missing$name " ;; esac
        else
          [ "$age" -lt "$limit" ] || out="$out$name idle ${age}s"$'\n'
        fi ;;
    esac
  done <<< "$rows"
  [ -z "$out" ] || { printf %s "$out"; exit 0; }
done
```

A worker waiting on the user is timed like any other: it asks in plain text
and ends its turn (`pickup-task` § Reporting to the coordinator), so it is listed idle
and reads `HIBERNATE`. One the user asked to answer in the question tool's
dialog is not listed idle while the dialog is open, so it is never matched.
A worker awaiting smoke is timed too, unless kept warm (§ Smoke wait). A
worker in a pull wait is never timed — a hand-off would stop its command,
and the pull timer keeps it warm instead.

A worker that ends its turn on a command it started and sends no
`PULL_WAIT` looks idle, and its hand-off would stop the command. The
watcher notices it through `scripts/new-shells.sh`: a shell under the
worker's process that sources a `shell-snapshots/` file runs a command its
Bash tool started, and one not yet asked about makes it print. The
coordinator never infers the worker's state from that: the worker owns it,
and is asked. Per line printed:

- `background <pids>` → send `STATE_CHECK <item>` and record it asked about
  those pids; the worker replies `PULL_WAIT` or `IDLE` (§ 6). Asked, it is
  still timed, and asked again only about a shell not on its list.
- `idle` → § Hand-off with `HIBERNATE <item>`.
- `no transcript` (two passes running) → ask the user to look at that worker.

An idle hand-off records what relaunches the item:

| Handoff phase | Relaunched by |
| --- | --- |
| `ready to land`, or `awaiting smoke` once approved | its landing turn — § 7.2 relaunches it only to sync or fix CI |
| `awaiting smoke`, not approved | the user asking to smoke it, kept warm, or describing a fix (§ Smoke wait) |
| `awaiting owner answer` | the user saying, in this session, that they will answer it |
| anything else | `resume`: the user's word, or § Resume |

**Timers.** The reminder and pull timers are one script, `<minutes>` being
15 for `remind` and, for `pull`, the idle watcher's `limit` in minutes; it
prints its own name:

```bash
for i in $(seq <minutes>); do sleep 60; mine || exit 0; done; echo <watcher>
```

- `remind` → remind the user, naming each worker waiting on the user — a
  hibernated one awaiting an owner answer included — never its question;
  each worker kept warm awaiting smoke; and each question this session
  asked still unanswered, by its letter.
- `pull` → send `PULL_PING <item>` to each worker kept warm. Its
  `PULL_ETA` reply, and this exit, keep both sessions' prompt caches inside
  their one-hour lifetime.

The reset timer waits for a wall-clock time, `<at>` being the `USAGE PAUSE`
mark's time in epoch seconds, and prints `reset` → § Usage limits:

```bash
until [ "$(date +%s)" -ge <at> ]; do sleep 60; mine || exit 0; done; echo reset
```

**Usage watcher.** `scripts/usage-check.sh` classifies the snapshot the
user's own status line script writes to `~/.claude/usage.json` on every
redraw: `rate_limits.five_hour` and `rate_limits.seven_day`, each with
`used_percentage` and `resets_at` in epoch seconds. A stale one is
accepted, a window whose reset has passed counts as empty, and with no
snapshot the run is `usage unwatched`. `<band>`
is `high` while the run state says `usage high`, otherwise `normal`:

```bash
while sleep 60; do
  mine || exit 0
  v=$(bash <this skill's folder>/scripts/usage-check.sh <band>)
  [ -z "$v" ] || { echo "usage $v"; exit 0; }
done
```

- `usage HIGH` → write `usage high` into the run state; the watcher restarts
  in the high band. From now on every § 1 also runs the script once, and
  acts on a `HIBERNATE` at once, so a turn that crosses the limit between
  two passes still catches it.
- `usage NORMAL` → drop `usage high`; the watcher restarts in the normal
  band.
- `usage HIBERNATE <limit> <resets_at>` → § Usage limits.
- `usage UNWATCHED <why>` → write `usage unwatched` into the run state and
  tell the user once, with the why: the run goes on with no usage limit
  watched. § Resume clears the mark.

## Removing a worker's session

Stop, check, remove — in that order, so nothing of the worker can still be
changing the worktree once it is checked. From the main checkout, with the
worker's id — the 8-character short id `claude agents --json` prints, never
the full session UUID, which matches no entry — and its worktree (`git
worktree list`):

Each script below is written to `${TMPDIR:-/tmp}/rm-<step>-<id>.sh` and run
with `bash <path>`. Any output → stop and ask; the session stays stopped
and is never removed, the run state lists its id as stopped until the
user's answer settles it, and its item is not relaunched until that session
is removed.

1. **Stop**, the whole script:

   ```bash
   id=<id>
   entry=$(claude agents --json --all | jq -c --arg id "$id" '.[] | select(.id==$id)')
   [ -n "$entry" ] || { echo "session $id not found"; exit 1; }
   pid=$(jq -r '.pid // empty' <<< "$entry")
   kids=$([ -z "$pid" ] || bash <this skill's folder>/scripts/descendants.sh "$pid")
   [ -z "$pid" ] || claude stop "$id" >/dev/null || { echo "claude stop $id failed"; exit 1; }
   end=$((SECONDS+60))
   while [ -n "$pid" ] && kill -0 "$pid" 2>/dev/null && [ "$SECONDS" -lt "$end" ]; do sleep 1; done
   if [ -n "$pid" ] && kill -0 "$pid" 2>/dev/null; then echo "session process $pid still running"; exit 1; fi
   left=$(for k in $kids; do kill -0 "$k" 2>/dev/null && ps -o pid=,command= -p "$k"; done)
   [ -z "$left" ] || { echo "the worker's processes outlived it:"; echo "$left"; exit 1; }
   ```

   The pid and its descendants are read before the stop: `claude agents`
   reports the pid null as soon as the stop is accepted, while the process
   is still exiting, and a background command the worker started survives
   the stop, re-parented to process 1.
2. **Check**, with the gate's own check appended — § 7.4's landing checks
   or § Hand-off's pushed check — each printing nothing when it passes and
   something when it fails:

   ```bash
   wt=<worktree>
   out=$(git -C "$wt" status --porcelain)
   [ -z "$out" ] || { echo "$out"; exit 1; }
   ```

   A process outside the worker, such as the user's dev server, never holds
   the removal: `claude rm` deletes the worktree under it.
3. `claude rm <id>`. It deletes the worktree, git's record of it and the
   local branch. A `kept` reply or a non-zero exit → stop and ask.

## Hand-off — hibernate, park and release

One procedure moves a worker's state into the durable record — its pushed
branch, the handoff note on its item, the run state — and removes its
session. A later worker starts fresh from that record (§ 5).

1. **Trigger**: `HIBERNATE <item>` (§ Hibernate), `HIBERNATE <item> — parked
   on <X>`, or `RELEASED <item>`. The worker runs
   `pickup-task` § Hand off and replies `HIBERNATED <item>`. From the
   message until its session is removed, the worker counts as hibernated
   for everything else this session would send it: § 7.2 waits for the
   removal and takes the hibernated path, and § Pre-merge sends it nothing.
2. **Remove** the session (§ Removing a worker's session). Its gate, with
   the branch the item's latest handoff names:

   ```bash
   [ "$(git -C "$wt" rev-parse HEAD)" = "$(git ls-remote origin "refs/heads/<branch>" | cut -f1)" ] \
     || echo "origin lacks the local head of <branch>"
   ```

   No handoff naming the branch also fails it. A handoff with
   `branch: none` has this gate instead:

   ```bash
   [ "$(git -C "$wt" rev-list --count origin/<main>..HEAD)" = 0 ] \
     || echo "commits not on origin/<main>"
   ```

   The branch stays on origin; for a released item, report it to the user —
   deleting a remote branch is theirs.
3. **Run state**: any pull wait, kept-warm or asked record of the item is
   cleared. A hibernated or parked item joins the hibernated list, with what relaunches it (§ The
   run state). A released item does not:
   release its claim now, never earlier — a replan before the old session is
   gone could launch a second worker on it — and it ranks with the rest.
   A handoff whose `question:` is not `none` also lists the item as waiting
   on the user, and the user is told that `pickup-<item>`'s handoff holds a
   question — in a whole-run hibernate, in § Hibernate's final message — never
   the question itself.

## Smoke wait — kept warm or handed off

A PR is **awaiting smoke** from a `READY_TO_LAND` whose `SMOKE:` line lists
steps until the user's § 7.1 answer. It holds no slot (§ 6 fill step), yet
is not approved: a smoke can change its head, so it sends no `PREMERGE`
(§ Pre-merge) and is no satisfied blocker (§ 1).

Its worker stays live or is handed off, never `claude stop`ped and left: a
stopped session can be given a process again and listed as a live idle
worker, and `claude rm` cannot remove a worktree's creator while keeping
the worktree.

- **Kept warm** while the user's latest § 7.1 answer is "not yet — keep it
  warm", or they ask for it later: the run state records it as `kept warm —
  awaiting smoke` (§ The run state), and its worktree stays for the user's
  dev server. Their next § 7.1 answer clears the record.
- **Handed off** otherwise, at its idle watcher line, the user's word or
  § Hibernate step 2: § Hand-off with `HIBERNATE <item>`, as for any worker.
  The removal deletes the worktree under any dev server running there.
  The user asking to smoke it later relaunches it (§ 5) at once, holding no
  slot (§ 6 fill step), kept warm; tell the user its new worktree path
  (`git worktree list`) to start the dev server on.
- **A fix is the user's to describe, in the worker's session.** On "not
  yet" with a fix, tell the user only that `pickup-<item>` needs them for
  it — relaunching it first (§ 5) if handed off, at once and holding no
  slot — never relay or summarise
  the fix. The item stays awaiting smoke until its next `READY_TO_LAND` and
  the user's answer.

## Hibernate

A session woken after its prompt cache expires reloads its whole transcript
uncached. Hibernating removes every session; resume launches fresh workers
that load only their item, handoff and branch. Never resume old workers
with `claude --resume`.

Triggered by any request from the user, in plain words, to wind the run
down so it can resume later — stepping away, pausing for the night,
"hibernate" — said in this session or written as free text after
`/pickup-epic <epic>` here. The intent decides; there is no fixed syntax or
argument order. A request that puts the wind-down off until a later event
— "keep going until something needs me, then hibernate" — is a wind-down
request like any other: it starts now and launches nothing new; only the
landings already approved keep going (step 1). It also runs unasked: at a
usage limit (§ Usage limits), and from its step 3 once the fill step
launches nothing and idle hand-offs have left no live worker, with the
landing queue empty, no landing in progress and no shared-resource grant
running — never while the run state is marked `USAGE PAUSE`, which `reset`
ends, or `DREAM PAUSE`, which § Dream's **Done** ends. Only the coordinator
hibernates: the request anywhere else would make a second coordinator
(§ Deviations). A wind-down, not an immediate stop.

**No question to the user once it starts** — from the request, or from the
unasked start. The user has stepped away, and a question waiting on them
holds the run open short of step 3. A decision this skill would otherwise
ask, of any kind § Asking the user lists, goes into the run state as held
back, and § Resume asks it. An approved PR whose landing needs the user — a
deviation, or a question open or held back on its item — stops at a safe
point and is recorded, not asked: its merge disarmed (`gh pr merge <N>
--disable-auto`; a stack's landing subagent sent `HOLD` before its merge),
its worker's session kept, and the run state listing it as stopped at its
step, no longer the landing in progress.

**Nor from any worker.** At the start, mark the run state `WINDING DOWN`,
then send `WIND_DOWN <item>` to every live worker, and to each one § 7.2
relaunches during the wind-down right after its launch: it asks the user
nothing more, holds each question for its handoff, pauses at its next
commit boundary and replies `WOUND_DOWN` (`pickup-task` § Messages from the coordinator).
A worker the user asked to answer in the question tool's dialog, with the
dialog open — listed `waiting` in
`claude agents --json` — reads it only once the dialog closes: tell the
user which ones. The user's own items get nothing.

1. Launch nothing new — § 7.2's relaunch of a hibernated lane to sync or
   fix it is part of its landing. Finish landing every PR already approved,
   in queue order (§ 7) — the landing in progress first — and wait for each
   shared-resource grant a project extension made (a GPU grant runs to its
   end); never cut one short. A landing stopped at a safe point leaves the
   rest of the queue to land, except lanes waiting behind it (§ 7.2). Step 1
   is done when every approved PR has landed or stopped that way.
2. Once step 1 is done — never mid-landing or mid-`SYNC` — § Hand-off for
   every live worker not already sent it and not kept at a stopped landing,
   with `HIBERNATE <item>`, and remove a running dream's session (§ Dream). Each reaches
   its next commit boundary before replying, so replies arrive over minutes.
   The user's own items stay listed in the run
   state as they are; hibernate never messages, stops or removes the user's
   session.
3. Once every worker is removed or kept at a stopped landing: mark the
   run state `HIBERNATED` in place of `WINDING DOWN`, end the
   run (§ The coordinator field), and say in the final message that this
   coordinator session is finished and safe to delete. It names each
   question this session asked still unanswered, by its letter, as carried
   to § Resume and answered there, never here.

## Usage limits — pause or hibernate

Launches never wait on usage: no slot is left empty on a forecast. Only
`usage HIBERNATE <limit> <resets_at>` stops work, `<limit>` being `5h` or
`7d` and `<resets_at>` its reset in epoch seconds.

- **`5h`, resetting sooner than the idle watcher's `limit` less 180
  seconds from now** — so `CONTINUE`, up to two minutes after the reset,
  reaches a worker paused at the start before its idle hand-off — **pauses
  in place.** Run
  § Hibernate's opening and step 1 — its no-question rule and `WIND_DOWN`
  included — with the run state marked `USAGE PAUSE until <resets_at + 60>`
  in place of `WINDING DOWN`, and keep every worker's session: no step 2
  or 3. The idle watcher still hands off a
  paused worker that reaches its limit.
- **`5h` resetting later, or `7d`** → § Hibernate, unasked, to its end.
  `7d` waits for the user. `5h` resumes by itself: right before step 3's final
  message, start the `successor` timer, detached rather than with
  `run_in_background` — its exit would wake this session on a cold cache,
  so this one is never re-invoked and sits idle until the successor removes
  it. Write § Watchers' opening lines, then the reset timer's loop with
  `<at>` being `<resets_at + 60>` and this in place of `echo reset`:

  ```bash
  claude --bg -n "<this session's name>" --permission-mode <this session's mode> \
    "/pickup-epic <epic> — replacing <this session's short id>"
  ```

  to `${TMPDIR:-/tmp}/pickup-epic-<epic>-successor.sh`, and from the main
  checkout run `nohup bash <that path> >/dev/null 2>&1 &`. Removing its pid
  file stops it, as for any watcher. The short id is the `id` of the
  `claude agents --json` row named this session's name; with no such row —
  a session `claude stop` cannot reach — leave out ` — replacing <id>`, and
  say in the final message that this session can be closed.

  The final message names the time the successor starts, in place of
  saying this session is safe to delete.

**At `reset`**, clear the `USAGE PAUSE` mark, then: `CONTINUE <item>` to each
worker sent `WIND_DOWN` that is still live, relaunch with `resume` (§ 5)
each one the idle watcher handed off meanwhile, start the usage watcher in
the normal band, ask the questions as § Resume's question step does, and
§ 1.

## Pause coordination — clear this session, keep the workers

For when this session's context is full. What the user wants the workers to
do tells it apart from the other two:

| The workers | It is |
| --- | --- |
| carry on while this session is cleared or replaced: "pause coordination", "reset the coordinator", "I want to clear you" | this section |
| stop, to resume later: "pause for the night" | § Hibernate |
| wait for a usage limit's reset; no request starts it | § Usage limits |

**It takes effect at the next break between landings**: when no landing is
between § 7.3's arming and its § 7.4 subagent's return, whatever it returned.
None there → the break is now; a PR still at § 7.2 does not delay it.

**Until the break** the run goes on as normal, launches, approvals,
pre-merges and the next PR's `SYNC` included; only § 7.3, arming another
merge, does not start. Record the request under `## User instructions`, as
`- pause coordination: "<the user's words>" — at the next break; arm no
merge`, and reply with what
the break waits for and roughly how long. A hibernate started before the
break replaces the request, and finishes: it too ends with a session safe to
delete.

**At the break**, before § 7.5's post-landing step or anything else starts:

1. Wait only for a shared-resource grant or a move check already running.
   Stop a post-landing step, queued or running: § Resume runs it.
2. **Write the run state**, every event so far acted on, marked
   `COORDINATION PAUSED` in place of the request, its long-gate holds and
   shared-resource pauses dropped: `AWAY` ends them.
3. Send `AWAY <item>` to every live worker (`pickup-task` § Messages from
   the coordinator).
4. End the run (§ The coordinator field). The final message says this
   session can be cleared or closed, gives the exact command that resumes,
   `/pickup-epic <epic>`, and says that until then nothing lands or
   launches, no idle worker is handed off, no usage limit is watched, and no
   worker's question is announced: look in the workers' sessions. With
   `DREAM PAUSE` marked, it adds that the dream can still be finished in
   `dream-<epic>`, that the resume picks its end up, whatever that session
   says, and that nothing needs relaying.

A report arriving after that changes nothing, the run state included: its
worker's `STANDING` restates it, and another session may hold the run.

## Resume

`/pickup-epic <epic>` in a new or cleared session, after `claude --resume`,
or the user writing in a coordinator session that hibernated or paused
coordination, starts with the check for another coordinator (§ The
coordinator field), then § 1 with the run state first. Then, when the run state is marked `COORDINATION PAUSED`: set
the coordinator field, send `BACK <item> — coordinated by "<this session's
name>"` to every live worker, and replace the mark with a `## Holds` entry
per worker, `awaiting STANDING`, lifted by its reply (§ 6). Until then
land, hand off or relaunch nothing of its item. Once all are lifted, serve
each shared-resource request still listed with no grant as if it had just
arrived. Free text asking to wind the
run down is § Hibernate's trigger, from here.
Otherwise:

- launched `— replacing <id>` → while the run state is still marked
  `HIBERNATED`, `claude stop <id>`, then `claude rm <id>`; either
  reporting no such session is fine. Not so marked, another session has
  resumed the run: two coordinators, a deviation — change nothing.
  Otherwise, remove any `successor` pid file (§ Usage limits): this session
  replaces it;
- this session's name differs from the coordinator field → `NOTE`
  every live worker with the new name, and set the field to it;
- the run state is marked `DREAM PAUSE` and `claude agents --json` lists
  `dream-<epic>` → send it `NOTE dream-<epic> — coordinated by "<this
  session's name>"`: a `DREAM_DONE` sent meanwhile may be lost, and this
  has it sent again (`dream` § 6);
- the run state, read back into a file, fails `scripts/run-state-check.sh` →
  rewrite it to the fixed headings (§ The run state) before launching
  anything: every fact still true, checked against the tracker, the PRs and
  the session list, and nothing they show is over;
- delete a request to pause coordination still under `## User
  instructions`: this resume meets it;
- subscribe to each live worker's idle notice once;
- clear any `usage unwatched` mark, then start the watchers (§ Watchers);
- a post-landing step may have been cut off: each `## Post-landing` line
  whose owed and finished commits differ → run that repo's step before any
  launch;
- the run state is marked `USAGE PAUSE` → nothing more here: `reset`
  (§ Usage limits), which the reset timer prints within a minute once its
  time has passed, carries on in place of the rest of this list;
- ask each question the run state lists as unanswered, put to the user or
  held back;
- the run state lists live workers sent `WIND_DOWN` — kept at a stopped
  landing, or left by a cut-off wind-down → § Hand-off with `HIBERNATE
  <item>` for each, never mid-landing or mid-`SYNC`. Each holds back every
  question until then; its `SAVED_QUESTION` notes carry them to the relaunch,
  which asks;
- the run state is marked `DREAM PAUSE` and `claude agents --json` lists no
  `dream-<epic>` → § Dream's hibernated-while-paused step;
- the run state is marked `WINDING DOWN` or `HIBERNATED` → clear the mark, and relaunch (§ 5)
  each item hibernated with `resume`, and each whose relaunch event
  happened meanwhile, in the fill step's order, while a slot is free (§ 6).

## Deviations — stop and ask

During a hibernate, record one instead (§ Hibernate), and stop the step it
arose in. Two coordinators → stop before step 3, leaving the coordinator
field as it is. A failed post-landing step → step 1 lands nothing further.

- A `[Cross-session delivery notice]` says a message was held or refused.
- Another coordinator is live in the repository (§ The coordinator field).
- An item claimed by someone else.
- A `PLAN_CHANGE` that touches an item already landed.
- `pr-cleanup` stops on one of its own deviations.
- A removal check fails (§ Removing a worker's session).
- A post-landing step fails — no launches until the user answers.
