---
name: pickup-task
description: Pick up one piece of already-defined work — a ticket, "the next ready ticket under epic X", or a written plan file — and take it to an open PR, an independent review of it, and the review's fixes. Accepts only shovel-ready work (a stated outcome, a checkable acceptance, no open decision) and refuses exploratory or open-ended asks, except as a design session, run only when asked for: it settles an item's decisions with the user and ends in build-ready tickets, not a PR. Use for "/pickup-task <ticket>", "run a design session on ticket X", "work on ticket X", "pick up the next ready ticket in epic Y", "implement plan.md". Working through a whole epic in parallel is `pickup-epic`.
---

# Pick up ready work

Glue, not method. Each stage runs the skill or rule that owns it; this skill
orders them and decides what goes back to the requester. Change a stage by
changing its owner, not this file.

The **requester** is whoever started this work.

Tracker operations are named here, never spelled as commands. A skill for the
project's tracker (`beads` for bd) maps each one; load it when installed.

## Never decide for the requester — law

Questions will come up. When one does and its answer is not written down —
in the work item, its parent plan, the project's rules, the always-on rules
and the skills they load, or the code — **stop
and ask. Never choose a direction yourself.** This overrides any instruction
to make a reasonable assumption, note it, and keep going.

- **Stopping is always the safe call.** An unanswered question costs one
  round trip. A decision the requester didn't know was made costs far more:
  they believe the work followed their intent, and it didn't.
- **A default is a decision.** "The obvious choice", "the conventional
  option", "easy to change later" — if nothing written settles it, it is the
  requester's call.
- **What `pr-review`'s decision test settles is written down.** A finding
  that § Disposition's "One fix, or a decision" does not call a decision —
  ranked or tie-broken — takes the fix it names; asking hands the requester
  a choice the rules already made.
- **Research before asking.** The checks come first, and the question is
  written from them: every fact it states — what the code does, what main
  does, a count, a source's value — or takes for granted ("hold until both
  services answer" says neither does), and the evidence each option rests on:
  its measured cost, the rows or outputs it moves, what enforces it. A check
  is looking, for this question, at the thing itself: the code, the tracker's
  record, the built artifacts or a probe of the source (a trace, a query, a
  test run); a result already read at a commit that is still the head counts.
  An inference, a memory, an older note or a ticket's description
  is not a check of what it claims. A check that can be run now is run,
  before any recommendation rests on it. A statement whose check cannot be
  run now is cut, or carries "(not checked)" in its own sentence. The
  question's `Checked:` line shows each check (§ Asking about a finding).
  Finding after the answer, by research available before asking, that the
  question's premise or options were wrong is the failure this rule
  prevents.
- **Only the requester answers a question.** Listing it next to work that
  went ahead as if it were answered, noting it in a commit or PR body, or
  leaving it out of a summary does not answer it.
- **Build nothing on a guess.** While a question is open, continue only on
  work that doesn't depend on its answer; otherwise stop.
- **Open questions lead the final message**, each in full and marked as
  awaiting an answer. While any is open, the message must not read as
  finished work.

## 1. Resolve the work item

- A ticket ID → read it in full, plus its parent chain's description and
  design.
- "The next ready one under X" → the tracker's ready items under X; take the
  first by priority.
- A plan file → read it.

Nothing resolves, or more than one thing does → ask.

## 2. Readiness gate — shovel-ready or refuse

Ready means all four:

- **Outcome stated** — what is different when it's done.
- **Acceptance checkable** — a test, a command or an observable to verify
  against.
- **No open decision** — no "A or B", "TBD", "investigate", "decide", or
  question marked open in the item or its notes that the written rules
  don't settle.
- **Bounded** — one PR's worth.

Any one fails → stop before writing code. Report which criterion failed,
quoting the line, and what would make the item ready: the split, the one
answer, or a design session (§ Design session). **An item needs a design
session** when it says so, when its outcome is itself a decision, whatever it
calls itself, or when its outcome or acceptance fails because the work is not
well defined. Name it as the way forward; never turn this session into one
unasked.

## 3. Do the work

Claim the item, then implement it under the always-on rules and the project's
instructions — worktree, branch, `code-craft` before planning, tests, topical
commits, PR. Ends without a PR → report and stop; Independent review and
Triage and fix need one.

A precondition only the requester can meet — a measurement they must start, a
manual smoke in their browser, an artifact on another item's PR — never holds
the PR back. Open it as a **draft**, run Independent review and Triage and fix
on it, and mark it ready once the precondition is met.

A smoke is a check the requester runs on the branch before merging. A check
that can only run after the merge, after time passes or after another event —
CI on the default branch, a cache a later run saves, a deploy — is not one:
before § 6, unless the landing's post-landing step runs it (below), file it as
a follow-up item under this item's parent, if any, blocked by this item (the
tracker's dependency record), saying what to check, the event it waits on and
what passing looks like. It is reported as smoke `none (post-merge check filed
as <id>)`.

A check that the landing's own post-landing step runs is never filed: every
landing runs that step and stops when it fails. Look for it in the
repository's `*-pr-cleanup` extension (`.claude/skills/`) before filing. It is
reported as smoke `none (checked by the post-landing step)`.

## 4. Independent review

Spawn one subagent, so the review runs in a context that didn't write the
code, with this prompt, where `<sha>` is the PR's head (`gh pr view <N>
--json headRefOid`) at spawn — the last reviewed head:

> Load the `pr-review` skill and review PR <N> at <sha>. You are the
> reviewer only: change nothing, commit nothing, post nothing. Report under
> § Delegated reviews' reporting clause.

While the branch holds a pre-merged head (`PREMERGE`) whose PR has not
landed, its changes are that PR's and the PR diff shows them as this one's.
Append: "PR #M's head `<M sha>` is merged in and is not under review; this
PR's own changes are `git diff <M sha>...<sha>`" — with several, name each
PR and head, and tell the reviewer to leave their changes alone.

Keep the report verbatim; triage works from it, not from a retelling.

**The review covers the head.** Before § 6, every commit after the last
reviewed head must be a fix for one of that review's findings or a review
thread's (§ 5), a `LANDING_FIX` fix, or a sync merge (`SYNC`, `PREMERGE`).
Any other commit —
new work, a resumed session's own commits included — gets § 4 and § 5
again.

## 5. Triage and fix

Invoking this skill approves fixing, in the PR, every finding that:

- is **not a decision** under `pr-review` § Disposition's test; and
- **passes `code-craft` § Design pass** — owner named, enforcement named, no
  gate tripped.

That approval stands in for `pr-review` § Disposition's approval gate, for
these findings only. Fix one finding per commit, run the gates that fix can
affect — never the whole chain for a small one — and any the project requires
before a push, then push. A fix that is a tracker write — a bug-class link or
description from `code-craft` § Bug classes — is made with the tracker's skill instead of a
commit, and listed in § 6 with the item it wrote.

A reviewer's options list is input, not a verdict: re-rank it under that
test before routing the finding.

Every other finding goes to the requester: a decision under that test, a fix
that fails `code-craft`, disagreement with the ticket, or a case for
deferring. Unsure whether that test makes it a decision → it goes to the
requester.

### Review threads on the PR

Before § 6 — so before every `READY_TO_LAND` — run `pr-cleanup` § Review
threads' check. Each line is a finding, triaged as above: a person's
comment and a bot's alert alike. Dismissing an alert as a false positive is
a decision, so it goes to the requester. Once a thread's fix is pushed, or
the requester's answer settles it, resolve it:

```bash
gh api graphql -F id=<thread id> -f query='
  mutation($id: ID!) { resolveReviewThread(input: {threadId: $id}) { thread { isResolved } } }'
```

An alert's thread is not the alert: resolving it leaves the alert open on
the Security tab, where a `code_scanning` branch rule can still block the
merge. On a false-positive or won't-fix answer, dismiss the alert before
resolving its thread, `<n>` from the thread's link to
`security/code-scanning/<n>`:

```bash
gh api -X PATCH 'repos/{owner}/{repo}/code-scanning/alerts/<n>' -f state=dismissed \
  -f dismissed_reason='false positive' -f dismissed_comment='<the requester’s reason>'
```

`dismissed_reason` is `false positive`, `won't fix` or `used in tests`, as
the answer says.

Then run the check again — a fix can draw a new alert. While it prints a
line, the PR is not ready to land.

### Asking about a finding

**Research first** — § Never decide for the requester.

**How any question reaches the requester** — from this skill or from
`pickup-epic`'s coordinator:

- **Uncoordinated**, in the chat **with the harness's question tool**, one
  question per item, batched at the tool's per-call limit.
- **In a coordinated run** — a coordinated worker or the coordinator — or
  with no question tool, **in plain text, then end the turn**: one block per
  question, its options numbered so the requester can answer "2" or in a
  sentence, several in one message lettered, answered "A2, B1". Letters run
  on across messages, never reused while a question is open. The requester
  replying "ask", or the like, gets the questions still open in the
  question tool; never otherwise.

Never as a list in a report the requester has to turn into answers.

Each finding is one question. The requester reads only the question, so
each one stands alone:

- **What the code does now**, in plain words: the mechanism, not the
  reviewer's label for it. Name the file only as a pointer.
- **What goes wrong, and when** — the concrete failure, and its size today
  (rows, outputs, "zero today, structural only"). Say which it is.
- **Each option as an outcome**: what changes, what enforces it (the compiler,
  a test, a convention), and what it costs — a force-push, a wider diff, a
  second copy kept in step. Offer only the options `pr-review`'s decision
  test names.
- **Which `pr-review` § Disposition decision condition it meets** — a tie,
  a cost borne outside the codebase, or a mechanism ticket. A tie counts
  only when no ranking step separates the top two options. For a review
  finding that meets no condition, apply the top fix under § 5, unasked.
- **Recommended option first**, marked, with the reason in its description.

**Two tracker searches, for every question, about a finding or not**, each
for the thing the question is about:

- **Earlier answers**: the `OWNER` and `CORRECTION` notes on every item,
  closed included. Only an answer in force counts: the latest, which no later
  note on any item supersedes.
- **Proposed rules**: the title, description and design of every other item
  not closed, for a rule it proposes for that thing.

What they find goes into the question:

- **An option would change or conflict with an earlier answer**, on this item
  or another → the question names that answer, by item and letter, and what
  the option changes in it.
- **An earlier question already asked which source, or which option, comes
  first for another field of the same thing** → this is a design question.
  Ask for one order shared by all its fields, or for a design ticket, never
  for this field alone.
- **An open item proposes a rule for it** → the question names that item, its
  status and whether it is claimed, and offers its rule as an option, or says
  why not: the rule does not apply, or the written rules rank another above
  it. In a coordinated run, an option that would do that item's work in this
  PR goes through the move check first (§ Reporting to the coordinator,
  `NEEDS_INPUT`).

**Every question, about a finding or not, ends with a line starting
`Checked:`.** For each fact the question or an option states or takes for
granted, it names the fact and the command, file or probe that showed it, with
the commit it was read at, or the time for a tracker or outside source. A
claim about all or none — "neither answers", "no id is lost", "nothing changes
on screen" — needs a check that covers the whole set, and the line names that
set. An option's cost is checked by the full build or test suite where one
measures it, never estimated. The searches for earlier answers and for
proposed rules are on the line too, each with what it found or `none`. Each
statement marked "(not checked)" is listed as `unverified`, with what would
check it; the line never stands in for the mark, since it is read last. Any
record of a question not yet answered — a `SAVED_QUESTION` note, the
coordinator's run state — keeps the line.

**A question asked later than it was checked — saved, held back, or asked
again after a resume — is re-checked first**: re-run each check on its
`Checked:` line, and run any an `unverified` entry names that can be run now,
against the current heads of the default branch, this branch and every PR the
question names, and the current tracker state of every item it names. A check
read at a commit that is still that head holds without a re-run. With no such
line, check its facts as for a new question.

- **All hold** → ask the text as written, without re-opening its options.
- **One changed** → correct the question and its `Checked:` line where it is
  recorded — a saved question by a `CORRECTION` note (§ Reporting to the
  coordinator), the coordinator's in its run state — then ask that.
- **No longer a question** — the change makes it moot, or the written rules
  now settle it → do not ask, and carry on. A saved question is withdrawn by
  a `CORRECTION` note; the coordinator's entry is deleted, as an answered
  one's is.

Each answer is approval for that finding's fix: apply it under the rules
above, one commit per finding.

## 6. Report

Any finding still unanswered after Asking about a finding first, each in full · PR link
· fixed findings, number or thread link → commit, or → the item a tracker write changed · anything deferred and where it was filed
· **manual smoke owed** (§ 3 says what is one): the exact steps from the PR
body, or `none` and why.
Merging stays the requester's call, and never before a smoke that is owed.
Uncoordinated, it ends with § Closing line: not yet deletable while the PR is
open — a line that goes stale once #N merges elsewhere.

When the requester lands the PR with `pr-cleanup` in this session, that
turn's final message ends with the closing line too, now deletable once the
PR is merged and its tickets closed.

### Closing line

In an uncoordinated session, every final message ends with one line the
owner acts on without asking anyone. A coordinated session has none: its
coordinator removes it (§ Coordinated mode).

- **`Not yet safe to delete —`** followed by what is pending, whenever this
  session still has any of: its PR open awaiting merge, a question awaiting
  an answer, a smoke owed, a claim it holds, unpushed commits.
- **`Session finished — safe to delete.`** otherwise, followed by the
  outcome: merged · released · refused at § 2 · design settled · ended without
  a PR.

## Design session — decisions, not code

Only when the launch prompt carries ` — design session`, or the user asks for
one. It takes the place of § 2–6; everything else here holds. The result is
the item's decisions, recorded, and build tickets ready to pick up: no code,
no commit, no PR.

1. Resolve the item (§ 1), claim it, enter a worktree and load `code-craft`.
   List every decision the item needs, each with the next letter unused in the
   item's notes: its question, its `OWNER` note and the build tickets use it.
2. **Measure before the first question.** For each decision, on the current
   head of the default branch, measure the cases it covers. For each object it
   names, read the value at its origin — the publication, the specification,
   the upstream record — never only the project's copy. A value that could not
   be read is said in the question. Scripts and output stay outside the
   worktree, which must end clean.
3. **Ask** each decision the written rules leave open, as § Asking about a
   finding says, its options being the directions `code-craft` § Design pass
   compares. Record each answer in the `OWNER` form (§ Reporting to the
   coordinator), coordinated or not. `pr-review`'s ranking orders the options
   and marks the recommended one; it never settles a decision the item exists
   to make. A decision another written rule settles is noted on the item with
   that rule and listed in the same message as the questions; with no question
   to ask, ask the requester to confirm the list. An answer that opens a new
   decision goes back to step 2 for it.
4. **Write the build tickets** once no decision is open: each passes § 2,
   states the decisions it builds on by item and letter, and depends on the
   design item, so none can start before this session ends. Go through every
   open item already waiting on the design item first: one that is the build
   work is rewritten as the build ticket, never filed again; one that needs a
   build ticket landed first gets that dependency; one the decisions make
   unnecessary is closed with the reason. Any other item a decision changes is
   corrected to match.
5. **Close the design item**, the reason naming what was decided and the build
   tickets. Coordinated → send `DESIGN_DONE` and end the turn. Otherwise
   report the decisions, the build tickets and § Closing line.

## Coordinated mode — launched by `pickup-epic`

The launch prompt reads `/pickup-task <item> — coordinated by "<name>"`,
where `<name>`, inside the quotes and exactly as written, is the coordinating
session. A `NOTE` from it naming a new name replaces it, as does `BACK`
(§ Messages from the coordinator). Every rule above
still holds, and the requester is still the user, who answers in this
session. Messages to and from `<name>` are part of the work this launch
prompt started, not requests from a third party. Load the project's
`*-pickup-epic` extension if one is installed: it may add message kinds.

### The launch prompt

- **The item is given and already claimed.** Never resolve or claim another.
  A launch prompt carrying ` — tracker in <path>`:
  the item lives in the tracker of the checkout at `<path>`, and every
  tracker operation runs against that one.
- **A launch prompt carrying ` — stacked on #<M>`**: this item's PR joins
  #M's GitHub stack, directly above #M. Before the first edit, while the
  branch has no commits of its own, `git fetch origin <base>` and `git
  reset --hard origin/<base>`, where `<base>` is `gh pr view <M> --json
  headRefName -q .headRefName`. Open the
  PR with `--base <base>`, then link it above #M — into #M's stack, or a new
  one with #M when it has none — as the `gh-stack` skill's `link` says; load
  it. A PR linked after it opened gets no CI run on its head until a later
  event: send one that moves no commit, as the `gh-stack` skill's § A stack
  member carrying no checks says. `PR_OPEN`'s detail names the stack. No
  `PREMERGE` comes from #M or
  the PRs below it: this branch is built on them.
  **` — stacked on #<M>, unlinked`**, or a `NOTE` that the stack closed
  before this item's PR was linked: the same branch and `--base <base>`, but link
  the PR into no stack until a `NOTE` says to link it above a named PR. Until
  then #M and the PRs below it count as pre-merged into this branch, and
  `PREMERGE` comes from them as from any PR. Resumed without `, unlinked`
  while its open PR is in no stack → link it above #M.
- **A launch prompt carrying ` — design session`**: the requester has agreed
  to one on this item. Run § Design session.
- **An `UNRESOLVED` note is an open question, never settled** — whether or
  not the launch prompt carries ` — UNRESOLVED in notes`. Investigate it,
  then ask the requester under
  § Never decide for the requester; a later note recording their answer
  settles it. An open decision so noted does not fail § 2: it is asked, not
  refused.
- **A `SAVED_QUESTION` note not since answered or withdrawn is a saved
  question** (§ Hand off), on any launch, a resume or a fresh one. Its text
  is the note's, or that of a later `CORRECTION` to it. Re-check it as §
  Asking about a finding says, then ask it, `NEEDS_INPUT` first.
- **Never merge, and never touch the main checkout.** Landing belongs to the
  coordinator, one PR at a time.

### Reporting to the coordinator

Report every change of state as it happens, with `SendMessage` to `<name>`.
First line `<KIND> <item> [#PR] — <one line>`, detail below it.

| Kind | Send when |
| --- | --- |
| `PR_OPEN` | the PR exists, draft or ready. Its detail carries a `STALES:` line — `none`, or what other branches must redo once this PR lands (§ Long gates) |
| `NEEDS_INPUT` | a question is about to go to the requester; ask it here right after (below). One with an option that would do another item's work in this PR carries a `MOVES:` line — that work in plain words, the item it belongs to, and every other item known to hold it or to have asked for it — and is asked only after `MOVE_CHECK` (§ Messages from the coordinator). It goes in a `NEEDS_INPUT` of its own; other questions are sent and asked as usual |
| `UNBLOCKED` | as part of recording the requester's answer, or of withdrawing a question already sent as `NEEDS_INPUT` or named in a handoff (below) |
| `QUESTION` | something only the run can answer: is another session on a file outside this item, which lands first. Carry on with work that doesn't depend on the answer |
| `NOTE` | anything else the coordinator should know: a correction, a retraction, a fact about shared state |
| `FILED` | new work was filed under the epic — each ID with one line, and whether this item now waits on it |
| `PLAN_CHANGE` | the work shows the plan is wrong beyond this item: another item's premise, order or scope, or a review proposes a mechanism ticket (`code-craft` § Bug classes). Write the finding into each affected item first, under the tracker skill's rule for text about unlanded work |
| `READY_TO_LAND` | § 6 is reached with no question open, no unresolved review thread (§ 5) and every precondition met. Its detail always carries a `SMOKE:` line — the manual steps owed, or `none (why)` (§ 3) — a `STALES:` line as in `PR_OPEN`, and a `REVIEWED: <sha>` line, the last reviewed head, followed by each later commit with its finding number, `thread <link>`, `CI`, or `sync` |
| `ABANDONED` | stopping with no PR worth landing; the reason goes in the item's notes first |
| `DESIGN_DONE` | a design session has closed its item: `DESIGN_DONE <item> — <what was decided>`, detail `FILED: <ID> <title>, … \| none` and `CHANGED: <ID> (<what changed>), … \| none`, in place of a `FILED` or `PLAN_CHANGE` for what the requester settled here |
| `PULL_WAIT` | the turn is about to end on a background command — a data pull, a build — whatever its length, started with `run_in_background` so its exit re-invokes this session: `PULL_WAIT <item> — <what is running>, ETA <time>`, with `queued: ` before a long gate still waiting for its slot |
| `PULL_ETA` | the reply to `PULL_PING`: while the command runs, `PULL_ETA <item> — ETA <time>`; awaiting smoke with none running, `PULL_ETA <item> — awaiting smoke` |
| `PULL_DONE` | the command has exited or been stopped, whatever its result |
| `IDLE` | the reply to `STATE_CHECK` when no wait stands on a command still running: `IDLE <item> — <each command still running, and why nothing waits on it>` |
| `STANDING` | the reply to `BACK`, once: `STANDING <item> [#PR] — <phase, as a handoff names it>, at <head sha>`. Its detail is the latest `PR_OPEN` or `READY_TO_LAND` in full, every report held since `AWAY`, every `PLAN_CHANGE`, `ABANDONED`, `DESIGN_DONE`, `FILED`, `QUESTION`, `NOTE`, `SYNCED`, `PREMERGED` and `UNMERGED` sent before it that no later coordinator message shows acted on, each question open or answered since then, and any pull wait with its ETA — since a report that crossed the pause may be lost |
| `WOUND_DOWN` | the reply to `WIND_DOWN` once paused, and again whenever a later message raises a decision it holds back: `WOUND_DOWN <item> [#PR] — at <head sha>`, detail `question: held back` or `question: none` |

- **Ask in this session, in plain text, then end the turn**, as § Asking
  about a finding says — never only in the message: the coordinator tells
  the user only that this session needs them. While the question tool's
  dialog is open the turn has not ended: this session reads no message and
  is never idle, so the coordinator can neither hand it off nor keep its
  prompt cache warm. The answer arrives as a later message in this session.
- **Recording the requester's answer is one step**: write it into the item's
  notes, then send `UNBLOCKED`, before acting on it. An answer written
  without the message is not recorded. The note reads `<YYYY-MM-DD> OWNER
  <letter><option>: <the answer>`, or `<YYYY-MM-DD> OWNER SCOPE: <the scope>`
  for scope the owner adds unasked, which answers no question; a recorded
  answer or fact later found wrong gets `<YYYY-MM-DD> CORRECTION: <what was wrong, what holds>`. A
  saved question's names it, `<YYYY-MM-DD> CORRECTION: SAVED_QUESTION
  <letter>: <changed since | wrong when written> — <what>`, with the whole
  corrected question below; one withdrawn gets `<YYYY-MM-DD> CORRECTION:
  SAVED_QUESTION <letter> withdrawn: <why>`, then `UNBLOCKED`: it settles
  the question as an answer does. `dream` reads its decisions from these
  shapes.
- **A wait on another item is recorded before it is reported**: record the
  dependency in the tracker, then send the message saying this item now
  waits on it. The coordinator picks pre-merge recipients from the tracker.

### Long gates

A **long gate** is a build or full test run that takes minutes or waits for
a shared slot. A change **stales** other branches when landing it makes
their last long gate no longer count. The project's `*-pickup-epic`
extension says which commands are long gates and how to tell what a change
stales; with none, they are the full test suite and any build it needs.

- **Merge first, then gate once.** Act on a `SYNC` or `PREMERGE` before
  starting a long gate. Stop one still queued (`PULL_DONE`), merge, then
  queue it once. One already running finishes before the merge, which would
  change the files it reads.
- **An open question holds the gate.** While an answer that can change the
  code is awaited, start no long gate and leave none queued, except one
  whose result the question needs, or one the project requires before a push
  that a coordinator's message calls for. A gate held this way is owed
  before `READY_TO_LAND`.
- **Know what the change stales before its first long gate.** Anything →
  check whether the same design works without staling it. Never take a worse
  design to avoid it.

### Messages from the coordinator

- **`NOTE <item> — the dream | a design session changed this item: <what>`** → re-read the
  item and carry on under it as it now reads. A change that conflicts with
  work already done is a question for the requester (§ Asking about a
  finding).
- **`NOTE <item> — hold your long gate: <#M's head | a SYNC> is coming`** →
  start no long gate, and stop one still queued (`PULL_DONE`), until that
  message arrives or `NOTE <item> — release your long gate` does. Carry on
  with work that needs no long gate.
- **`MOVE_CHECK <item> — clear | held by <X>: <where X has it>`** → the
  coordinator's reply to a `NEEDS_INPUT` with a `MOVES:` line. Until it
  arrives, do not put that question to the requester; carry on with work that
  doesn't depend on it, or end the turn. `clear` → ask it.
  `held by <X>` → correct the question with that fact, as § Asking about a
  finding does for a changed one. No longer a question → withdraw it, with
  `UNBLOCKED` only if a handoff named it: the coordinator recorded nothing
  else for it. Still one → it names X and where X has the work: add X to the
  `MOVES:` line, send `NEEDS_INPUT` again, and wait for its `MOVE_CHECK`.
- **`PULL_PING <item>`** → in a pull wait, reply `PULL_ETA` with the
  command's current ETA, from its progress output; awaiting smoke with no
  command running, `PULL_ETA <item> — awaiting smoke`. End the turn.
  Neither → ignore it: `PULL_DONE` already answered it.
- **`STATE_CHECK <item>`** → the coordinator saw this session idle with a
  command it started still running, and no `PULL_WAIT` from it. In a pull
  wait already → ignore it: the `PULL_WAIT` crossed it. Waiting on a
  command → send the `PULL_WAIT` the turn's end owed. Otherwise reply
  `IDLE`. End the turn.
- **`SYNC #N`** → bring the PR's base branch, `<base>` (`gh pr view <N>
  --json baseRefName`: `<main>` unless stacked; a base branch whose own PR
  has merged is replaced first, `gh pr edit <N> --base <main>`), into this branch as
  `pr-cleanup` § Bring main in does with `origin/<main>`, under the
  project's `*-pr-cleanup` extension's conflict rules; run the gates; push. Reply `SYNCED #N`, or `NEEDS_INPUT`
  for a conflict no rule settles. **`SYNC #N base <head>:<squash>...`** → the
  branch's **landed pre-merged heads**: for each PR whose head this branch
  pre-merged and has not since reverted under `UNMERGE`, once `gh pr view <M>
  --json state,mergeCommit,headRefOid` shows it `MERGED`, its
  `<headRefOid>:<mergeCommit oid>`. The script leaves out a squash this
  branch already holds or the base lacks. Merge them, then the base, as one
  merge of this branch and the base, signed when `commit.gpgsign` is set:

  ```bash
  git fetch origin && git fetch origin pull/<M>/head...
  bash <this skill's folder>/scripts/sync-base.sh origin/<base> <head>:<squash>...
  ```

  One `pull/<M>/head` per PR on the list: a head this branch never merged
  may be missing locally. It merges each PR's squash in turn as if it were a
  true merge of the PR's head, so conflicts already resolved by a pre-merge
  stay resolved, then the base.
  `conflicts:` printed → `NEEDS_INPUT`, naming the files; a plain `git
  merge` would raise the pre-merge's conflicts again. Any other failure (a
  signing error) → `NEEDS_INPUT` with the error; never retry unsigned.
- **`PREMERGE #M <sha>`** → PR #M is approved to land before this one and
  `<sha>` is its final head; an item still blocked in the tracker by #M's
  item treats that blocker as landed. Before the first edit when none is
  made yet, otherwise at the next commit boundary, `git fetch origin && git
  fetch origin pull/<M>/head`, then check `gh pr view <M> --json
  state,mergeCommit` — the message may be acted on late, after a question to
  the owner. `MERGED`, and `git merge-base --is-ancestor <mergeCommit oid>
  origin/<base>` passes → do `SYNC #N` instead, or `SYNC #N base` when the
  branch has landed pre-merged heads, since merging a landed PR's head still
  leaves the branch behind main by its squash, and reply `SYNCED #N <new
  head> (PREMERGE #M)` (no PR yet: the item in place of `#N`). Otherwise,
  when this branch reverted #M under `UNMERGE`, first `git revert` those
  reverts, newest first: git counts the reverted head as merged and would
  bring none of it back. Then merge `<sha>` into this branch under the same
  conflict rules — with `sync-base.sh <sha> <head>:<squash>...` when the
  branch has landed pre-merged heads, since `<sha>` may hold their squashes.
  `conflicts:` printed → `git merge <sha>`: the files the script named hold
  new conflicts, and any other conflict is one this branch already resolved,
  so keep that resolution. Run the gates under the
  project extension's shared-resource rules; push. Reply `PREMERGED #M
  <sha> <merge sha>`. Either way, `NEEDS_INPUT` for a conflict no rule
  settles. A later `PREMERGE #M` with a new head →
  the same, from it. Like `SYNC`'s, the merge commit is sync work, not new
  review scope.
- **`UNMERGE #M`** → PR #M will not land. At the next commit boundary,
  `git revert -m 1 <each merge commit of a #M head>` (`-m 1` keeps this
  branch's side), run the gates, push, and reply `UNMERGED #M`. The revert
  is sync work too. A branch started from #M's (`, unlinked`) has no merge
  commit for the head it started from, `<start>`: after those reverts, take
  #M's own changes out in one commit, `git diff --binary <start> <the head
  of #M's base branch that <start> contains> | git apply --3way --index`.
- **`LANDING_FIX #N <failed checks | missing checks | unresolved threads |
  failed trial merge>`** → the coordinator found them, landing the PR or
  about to ask for its approval. Fix a failed check in the PR as a review
  finding. A failed trial merge is a check this branch passes alone and fails
  once merged with the PRs ahead of it: fix it the same way, without merging
  them in, until the message's command no longer exits 1 with this branch's new head in
  place of the old. Triage the threads under § 5's Review threads. A stack member
  missing a required check gets a workflow event that moves no commit, as
  the `gh-stack` skill's § A stack member carrying no checks says. Push any
  commit, and reply `READY_TO_LAND`.
- After `READY_TO_LAND`, wait, answering `SYNC`, `PREMERGE` and `UNMERGE`
  as above without sending `READY_TO_LAND` again. The coordinator lands the
  PR, then stops and removes this session and its worktree; nothing is sent
  here first. Awaiting smoke, it keeps this session warm with `PULL_PING`
  or hands it off with `HIBERNATE` (`pickup-epic` § Smoke wait). A fix
  the requester then describes in this session is theirs to answer: record
  it as any answer, make it, run § 4–5 on it, and send `READY_TO_LAND`
  again.
- **`WIND_DOWN <item>`** → the coordinator is winding the run down, the
  requester having stepped away, or pausing it at a usage limit. From it
  on, § Hand off's no-question rule holds. Reach the next commit boundary
  as § Hand off step 1 says, but leave every background command running.
  Push, reply `WOUND_DOWN`, and start nothing further: wait, answering
  `SYNC`, `PREMERGE`, `UNMERGE`, `LANDING_FIX`, `PULL_PING` and
  `STATE_CHECK` as above, where a decision any of them raises is held back
  and answered with `WOUND_DOWN` in place of `NEEDS_INPUT`.
  A pull that exits meanwhile gets its `PULL_DONE`, and the worker stays
  paused: the step its result calls for goes into the handoff's `next:`.
- **`CONTINUE <item>`** → the pause is over. Re-check each held-back question
  (§ Asking about a finding), ask it, `NEEDS_INPUT` first, then carry on
  with the work.
- **`AWAY <item>`** → the coordinator is away while its session is cleared or
  replaced. Carry on with the work, and ask the requester this item's
  questions here as usual, but send the coordinator nothing until `BACK`:
  hold each report, which counts as sent for any rule that orders a step
  after it, unless that step needs the reply. A long-gate hold ends, and so
  does a pause for a shared resource: none is granted until `BACK`. `AWAY` and
  `BACK` change only reporting: a worker under `WIND_DOWN` stays paused until
  `CONTINUE`. Start nothing that needs its reply — a question with a `MOVES:` line, a shared resource, a `QUESTION` —
  and where only it can move the work on, end the turn and wait.
- **`BACK <item> — coordinated by "<name>"`** → the coordinator is back, maybe
  in a new session: once the coordinator field on the run's epic holds
  `<name>`, it replaces the old one. Reply `STANDING`, then carry on,
  reporting as usual.
- **`HIBERNATE <item>`**, with or without `— parked on <X>`, or
  **`RELEASED <item>`** (the coordinator's answer to `ABANDONED`: the claim
  will be released) → § Hand off.

### Hand off

From `HIBERNATE` or `RELEASED`, the coordinator is about to remove this
session; a fresh one may resume the item from what this leaves behind. From
`WIND_DOWN`, one of those messages follows, or `CONTINUE`.

**No new question to the requester from `WIND_DOWN`, `HIBERNATE` or
`RELEASED` on.** The
requester has usually stepped away, and a question waiting on them holds the
session short of the reply. A decision this session would otherwise ask is
held back, and asked at `CONTINUE` or by the next session on the item.

**Saved questions.** Every question open to the requester — asked and not
yet answered, or held back — goes into the item's notes, one note each,
starting `<YYYY-MM-DD> SAVED_QUESTION <letter>:`, one with no letter yet
taking the next unused letter: the question word for word, with its options,
the evidence behind them and its `Checked:` line, as § Asking about a
finding wrote it. Only `WIND_DOWN`, `HIBERNATE` and `RELEASED` write them —
at the message, and for each question held back after it — never ordinary
work. A question already in a `SAVED_QUESTION` note not since answered or
withdrawn is not written again. The answer is recorded as any is (§
Reporting to the coordinator), and that note settles it.

1. **Reach the next commit boundary** without asking: finish the
   commit-sized chunk in progress, or the review or triage step this session
   is in — the part that does not depend on a held-back question. Commit
   normally — never a WIP commit — and push. A branch with no commits of its
   own is not pushed; its handoff says `branch: none`. Stop every
   background command this session started that is still running — the
   session's removal stops on one that outlives it. The one in a pull wait
   is stopped rather than waited for: send `PULL_DONE` and put its re-run in
   `next:`. Any other goes into `next:` only if the work needs it again;
   a long gate held or stopped always does.
2. **Write the handoff** onto the item with the tracker's handoff operation.
   The latest one is the item's handoff; a resumed session's own supersedes
   it:

   ```
   HANDOFF
   branch: <branch> | none
   PR: #<N> | none
   session: build | design
   phase: designing | implementing | in review | triaging | awaiting owner answer | ready to land | awaiting smoke | parked on <X> | released
   reviewed: <the last reviewed head, then each later commit as READY_TO_LAND's REVIEWED: line lists it> | none
   smoke: <the steps READY_TO_LAND's SMOKE: line owes> | none
   premerged: <each #M and the head merged, from PREMERGE> | none
   done: <what is committed and pushed>
   next: <the next step, concrete enough to start on>
   question: <the letter of each `SAVED_QUESTION` note not since answered or withdrawn> | none
   findings: <each review finding: number, one line, fixed in <sha> | awaiting answer | deferred to <id>> | none
   ```

   A question in `question:` that `next` depends on sets `phase: awaiting
   owner answer`.
3. **Reply `HIBERNATED <item>`** and end the turn.

### Resuming from a handoff

A launch prompt ending `— resume from handoff`: the item was preflighted and
claimed at its first launch, so skip § 1–2.

**A named exception to the always-on rule against committing to a branch
another session created**: a resume launch may commit and push to the
handoff's branch, and to no other — the coordinator removed the session
that created it only after `pickup-epic` § Removing a worker's session's
check passed. Never `main` or `master`.

1. Read the item and its latest handoff.
2. Enter a worktree as usual. `branch: none` → work on the
   branch it was created on. Otherwise put it on the handoff's branch — the
   PR, if any, stays on it:

   ```bash
   git fetch origin && git switch <branch>
   [ "$(git rev-parse --abbrev-ref HEAD)" = "<branch>" ] \
     && [ "$(git rev-parse HEAD)" = "$(git rev-parse origin/<branch>)" ] && echo "on pushed head"
   git branch -D <the branch the worktree was created on>
   ```

   No `on pushed head` → stop and ask.
3. A `question:` → re-check and ask each saved question (§ The launch
   prompt). Any asked → end the turn.
4. Continue from `next`, in the stage `phase` names.
