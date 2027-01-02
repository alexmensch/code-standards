# Hooks

Three Claude Code hooks, installed together by `INSTALL.md` § 6.

## Files

```
review-design-reminder.sh   review reminder; skill names in REVIEW_SKILL / DESIGN_SKILL
hook-lib.sh                 sourced by all three and test.sh: is_skill (x, prefix:x), invoked_skill, install_scope, deny_pretooluse
installed-copy-guard.sh     denies edits to installed copies of this bundle
skill-guard.sh              denies an edit until the skill its file needs is loaded; rules in SKILL_GUARD_RULES
settings.snippet.json       the settings.json entries, with a <HOOK_DIR> placeholder
test.sh                     behavioural tests for all three, plus the bundle's skill bodies checked for
                            loader-substituted text and unclosed fences (the repo's skills/, or installed
                            copies carrying the installed-copy notice), pickup-task's
                            scripts/sync-base.sh on each lane history and
                            scripts/sync-only.sh on each kind of head move and
                            scripts/trial-merge.sh on branches that fit and do not, pickup-epic's
                            scripts/unnamed-tickets.sh and
                            scripts/run-state-check.sh, pr-cleanup's
                            scripts/watch.sh and scripts/stack-pins.sh against a stubbed gh,
                            and, from the repo only, scripts/sync-installed.py:
                            bash test.sh
```

## Review design reminder

A review runs over many turns, but `code-craft` is loaded once, at its start.
Every later turn that proposes a fix, a test or an alternative is a design
decision made against a skill that is by then far back in the context. Once a
review starts, this hook adds one line to every later prompt in that session:
apply `code-craft` § Design pass, and state the owner and what enforces each
proposed change.

It is a pointer, not a reload: the skill is already in context, and invoking
it again would append another full copy every turn. The line says to load it
only if it is gone, which is the case after context compaction.

### How it arms

A marker file at
`${TMPDIR:-/tmp}/claude-review-design-reminder/active-<session_id>`, keyed on
the payload's `session_id`, because a prompt hook and a tool hook are not
guaranteed to share a parent process. A review starts two ways, so two routes
set it:

1. **A prompt whose first word is `/pr-review`**, scoped spellings included.
   A slash command expands inline, with no Skill tool call. A mention later in
   the prompt, a longer name, or a path ending in the name does not arm.
2. **A `Skill` tool call naming `pr-review`** (PreToolUse, matcher `Skill`),
   for a review the skill's own description triggered.

Once armed, every prompt in that session carries the line, including the
arming turn. Nothing clears it: fixes after the review are design turns too,
and the marker dies with the session's temp files.

**Fails open.** No `session_id`, no `jq`, an unwritable state folder — each
exits silently, and it never blocks a tool call. A missing reminder costs less
than a broken prompt.

## Installed-copy guard

The bundle repo is the one owner of every installed file. An edit made to an
installed copy drifts from it silently, and the next update has to merge it
back by hand. This hook denies `Edit`, `Write`, `MultiEdit` and `NotebookEdit`
on:

- any file in an installed skill folder (from the marker's `skills=`, renames
  and skips applied),
- any file in this hook folder,
- the rules file, when the edit would change the `code-standards:begin`…`end`
  block (markers count only at the start of a line). Edits elsewhere in that
  file pass, including ones that use a marker line as their anchor.

It also denies a `Bash` command that writes to one of those paths, or to the
rules file as a whole. The written paths are, per simple command: a redirect's
target other than `/dev/null`; every operand of `sed -i`, `perl -i`, `tee`,
`rm`, `truncate` and `mv` (whose sources are removed); the destination of
`cp`, `install`, `ln` and `rsync` — the last operand, or `-t` /
`--target-directory`; the starting folders of a `find` that carries `-delete`
or runs one of those commands through `-exec` / `-execdir` / `-ok`. A write command counts only where a command runs: first,
after `NAME=value` assignments, or after a prefix command (`sudo`, `env`,
`xargs`, `timeout`, …) and its options; a write command's name as another
command's argument (`grep rm`) is not one.
Each path-like one, with `~`, `$HOME` and the payload's `cwd` resolved, goes
through the same path check. A guarded path that is only read — a script run,
`cp`'s source, an `ls` argument — passes beside an unrelated write; a write
tool not on that list passes too.

The denial names the bundle path and the source repo (the marker's
`source=`), so the agent makes the change there and opens a PR, then syncs
with `UPDATE.md`. It finds the rules file from its own location: the scope
folder two levels up (`~/.claude` or `<repo>/.claude`), then `CLAUDE.md` in
it, or `CLAUDE.md` / `AGENTS.md` beside it.

**Syncing.** An agent following `INSTALL.md` or `UPDATE.md` by hand writes
installed copies with its own tools, so it holds the guard open with a
`.sync-in-progress` file in this folder, and removes it when done. The file is
not per session: while it is under 15 minutes old, every session's edits pass.
An older one is ignored, so an abandoned sync re-arms the guard by itself.

**Fails open.** No `jq`, no rules file with a marker, or a payload with no
path — each exits silently.

## Skill guard

A rule in prose — load `cube-css` before touching a stylesheet, `code-craft`
before any code change — is skipped exactly when the edit looks too small to
need it. This hook makes it a gate: an `Edit`, `Write`, `MultiEdit` or
`NotebookEdit` on a file a rule names is denied until that rule's skill has
been invoked in the session.

Rules are one per line in `SKILL_GUARD_RULES` — a skill name, then the file
globs it covers; the first rule whose glob matches the path wins. Defaults:

```
cube-css    *.scss *.css
code-craft  *.ts *.tsx *.js *.mjs *.cjs *.py *.sh *.wgsl *.glsl
```

**How it arms.** A skill invocation naming a rule's skill, scoped spellings
included (`is_skill`), writes
`${TMPDIR:-/tmp}/claude-skill-guard/<skill>-<session_id>`, suffixed
`-<agent_id>` when the payload comes from a subagent, whose context holds only
the skills it loaded itself. An edit passes once that marker exists. As with the review reminder, two routes invoke a skill: a
`Skill` tool call (PreToolUse, matcher `Skill`), and a prompt whose first word
is the slash command (`UserPromptSubmit`, run as `skill-guard.sh prompt`). The denial names the marker, so a harness that never runs
PreToolUse on `Skill` calls can arm by hand instead of looping on the skill.

**Fails closed.** Without `jq` it cannot read the payload, so every call
under its PreToolUse matcher exits 2 with the reason on stderr — `Skill`
calls and unguarded files included; only the prompt entry stands aside. With
`jq`, a guarded edit whose payload has no `session_id` exits 2 the same way,
a `Skill` call is never blocked, and a file no rule names always passes. An
edit made without the skill is the failure this hook exists to stop.

## Disabling

Remove the entries from `settings.json`: the reminder has one under
`PreToolUse` (matcher `Skill`) and one under `UserPromptSubmit`; the
installed-copy guard has one under `PreToolUse` (matcher
`Edit|Write|MultiEdit|NotebookEdit|Bash`); the skill guard has one under
`PreToolUse` (matcher `Skill|Edit|Write|MultiEdit|NotebookEdit`) and one under
`UserPromptSubmit`. To silence
the reminder for the rest of one session without editing settings, delete
that session's `active-<session_id>` marker.
