# code-standards

Portable rules and skills for AI coding agents: code design, refactoring, code
review and write-time quality. Language- and repo-neutral.

## Install

Point an agent session at the install prompt:

> Read `<path-to-this-repo>/INSTALL.md` and follow it.

It asks whether to install for the user or for one project, checks for
existing skills and rules with the same names or subjects, offers to rename
or replace, and reports what went where.

To update an existing install, point a session at `UPDATE.md` instead. It
merges bundle changes into the installed copies and keeps local edits,
asking where both sides changed. `scripts/sync-installed.py` does the case
where nothing needs asking.

## What's here

| Path | Loads | What it is |
| --- | --- | --- |
| `AGENTS.md.fragment` | Always, from the rules file | Tool attribution · code comments · never document absence · directives state the general rule · DRY · code-structure checks · commit granularity · PR descriptions · large-PR honesty · stale context · applying written rules |
| `skills/code-craft/` | On design, refactor, review, recurring bug | Design pass, refactoring, review lens, bug classes; `references/` holds the smells table, patterns admissible by force, and write-time patterns |
| `skills/pr-review/` | On a review request | Review priority order, resource and performance cost, diff efficiency with numbers (`scripts/diff-shape.sh`), plan drift with the open tickets a landing makes false listed from a ticket export (`scripts/stale_tickets.py`), epic goals and recurrence (history lookup on a goals breach or a bug), directive wording and placement, disposition of findings |
| `skills/pr-cleanup/` | Claude Code + GitHub only; on "merge / land PR N", "/pr-cleanup" | Lands a named PR: merge the default branch in, signature check, unresolved-review-thread check, squash-merge or arm auto-merge and watch — or land a caller-pinned GitHub stack with `gh stack merge` once every member is green — close tickets, remove the worktree, fast-forward local main; loads a project's `*-pr-cleanup` extension |
| `skills/pickup-task/` | On "work on ticket X", "/pickup-task" | Takes shovel-ready work only: readiness gate, implement, PR, `pr-review` in a subagent, fix the findings `code-craft` settles, hand every decision back — researched first, each fact's check shown on a `Checked:` line and an unchecked statement marked in its own sentence, asking only what `pr-review`'s ranking leaves open, naming any earlier answer an option would change and any open ticket that already proposes a rule for the same thing; under `pickup-epic`, asks in plain text and ends its turn so a worker waiting on the user can be handed off, syncs a lane onto its base and landed pre-merges (`scripts/sync-base.sh`), builds a stacked item on the PR below it, reports every background wait it ends a turn on (`PULL_WAIT` / `PULL_ETA` / `PULL_DONE`), answers a check on a command still running with its own state (`STATE_CHECK` → `PULL_WAIT` / `IDLE`), runs each long build or test once, and on a wind-down pauses without asking anything (`WIND_DOWN` / `WOUND_DOWN`), carrying on at `CONTINUE`; works on while the coordinator's session is replaced (`AWAY` / `BACK` / `STANDING`); saves every open question word for word as a `SAVED_QUESTION` note at any hand-off, re-checked before it is asked; run as a design session, only when asked for, settles an item's decisions with the user from measured cases and original values, and ends in build-ready tickets, not a PR |
| `skills/pickup-epic/` | Claude Code only; on "work through epic X", "/pickup-epic" | Coordinates a planned epic: a just-in-time queue over its dependency graph, a `pickup-task` background session per ready item, a design session for one not well defined, launched only on the user's yes, lanes kept off each other's files, one landing at a time with per-PR approval, asked only once a throwaway merge with the approved PRs ahead passes the whole-tree checks the project names (`pickup-task`'s `scripts/trial-merge.sh`), a dependent chain the user chooses landed as one GitHub stack, closed to new members once every open one is approved, an approved PR's head re-sent to lanes holding it only when `pickup-task`'s `scripts/sync-only.sh` finds more than clean merges of its base, landings ordered so long builds are not repeated, a replan on every worker report, the user told of a worker's question only once it is posted in the worker's session, whatever it credits to the user quoted in their words and its own ideas put to them as proposals first, a check that no other item holds the work before a worker asks to move it into its PR, a run state on the epic that survives compaction and resume, a current record under fixed headings that `scripts/run-state-check.sh` refuses once it grows into a log, one live coordinator per repository, a pause of coordination alone, so its session can be cleared while the workers carry on (`AWAY` / `BACK`), hibernation into handoffs that fresh sessions resume from — per idle worker before its prompt cache expires, timed from its last model call (`scripts/idle-age.sh`), and for the whole run on request or once none is left; an idle worker still running a command it reported no wait on is asked its state (`scripts/new-shells.sh`); a ping inside the cache lifetime that keeps a worker waiting on a long background command warm instead; reminders of unanswered questions; a usage watcher on the status line's snapshot (`scripts/usage-check.sh`) that pauses the run in place when the five-hour limit resets inside the cache lifetime, and hibernates it otherwise; a `dream` session every 10 landings that the user talks to and ends there, its `DREAM_DONE` message telling the coordinator, holding only launches of new items and plan changes while it runs, after which every open kaizen ticket joins the run unasked and launches first, the hold lifting once `scripts/unnamed-tickets.sh` finds none missing from the run state; loads a project's `*-pickup-epic` extension |
| `skills/pickup-epics/` | Claude Code only; on "run epics X and Y together", "/pickup-epics" | Extends `pickup-epic` to several epics in one run: one landing queue, dream count and hibernation, a default cap of 4 workers per epic shared as one pool in which no epic with launchable work goes without a slot, epics joining and leaving mid-run, and a resume from any one of them |
| `skills/dream/` | GitHub, and a tracker skill that maps its ticket export; on "/dream", and every 10 landings of a `pickup-epic` run | A loose step back over a window of merged PRs: a digest of raw cross-PR facts from a ticket export (`scripts/digest.py`), a read-only pass that picks its own leads and keeps only forward-acting, confirmed items, a lettered report under an ASCII banner with direct feedback split into what the owner could do differently and what the process should, and approved items written as ticket edits or new tickets under a standing kaizen epic, each re-checked by the next two dreams; one a coordinator launched tells it when the owner is done; loads a project's `*-dream` extension |
| `skills/beads/` | Projects tracked with `bd` only; whenever a session runs `bd` | `bd` command syntax and its traps: dependency argument order, silent truncation, parentage from the `parent` field, filing under the deepest fitting epic, closing with a reason |
| `hooks/` | Claude Code only | Keeps the design pass in front of the model on every turn of a review, denies edits to installed copies, and denies a stylesheet or code edit until `cube-css` or `code-craft` is loaded — `hooks/README.md` |
| `scripts/` | Run from this repo, never installed | `sync-installed.py` updates an install to `HEAD`, or refuses and writes nothing when a piece needs a person (`UPDATE.md` § 3); `post-landing.sh` runs it on the user install, then the installed hook tests |
| `.claude/skills/code-standards-pr-cleanup/` | Landing a PR of this repo | This repo's `pr-cleanup` extension: its gate, and `scripts/post-landing.sh` as the post-landing step |

The fragment is the always-on half: short enough to load in every session,
and it names the skill to load for the full pass.

## Developing

- `bash hooks/test.sh` — the hooks' behavioural tests, the skill checks, and
  the tests of every skill script and of `scripts/sync-installed.py`; each
  check's name says what it covers.
- `bash skills/pr-review/scripts/diff-shape.sh <base>` — run from inside any
  repo to check the bucketing.
- Skills cross-reference each other and the fragment by section name. A
  heading rename is a search across the whole repo, and `INSTALL.md` § 3
  lists every place a skill name appears.
- Every check a skill tells the agent to run must be able to fail: state what
  output means *no* before adding one.
