# Install prompt

Instructions for an AI coding agent installing this bundle. A person starts
it with: *"Read `<path-to-this-repo>/INSTALL.md` and follow it."* To update
an existing install, use `UPDATE.md` instead.

Work through the steps in order. Ask the user only where a step says to;
everything else has a default.

**Installed copies are guarded.** Where a hook folder from a previous install
exists (§ 2), `touch <hook folder>/.sync-in-progress` before the first write
to an installed file, and `rm -f` it after the last; without it the
installed-copy guard denies those writes (`hooks/README.md`).

## 1. Read the bundle

Read every file in this repository before installing anything: `README.md`,
`AGENTS.md.fragment`, every `skills/*/SKILL.md` and its `references/` and
`scripts/`, and `hooks/`. Nothing gets installed unread.

Record the bundle version: `git -C <this-repo> rev-parse --short HEAD`.

## 2. Choose the harness and the scope

Identify the harness running this session. Then ask the user one question:
**install for this user (every repo), or for one project?** Default to the
project the session is in, if any.

| Piece | Claude Code, user scope | Claude Code, project scope | Other harnesses |
| --- | --- | --- | --- |
| Always-on rules | `~/.claude/CLAUDE.md` | `<repo>/CLAUDE.md`, or `<repo>/AGENTS.md` when `CLAUDE.md` links to or imports it | The harness's always-loaded rules file (`AGENTS.md` for most) |
| Skills | `~/.claude/skills/<name>/` | `<repo>/.claude/skills/<name>/` | The harness's skill folder if it has one; otherwise `<repo>/docs/agent-skills/<name>/`, plus a trigger line per skill in the rules file (§ 4) |
| Hook | `~/.claude/hooks/code-standards/` + `~/.claude/settings.json` | `<repo>/.claude/hooks/code-standards/` + `<repo>/.claude/settings.json` | Not installed — it uses Claude Code's hook events |

`pr-cleanup` drives GitHub through `gh` and Claude Code's worktree and
monitor tools, and `pickup-epic`, with its extension `pickup-epics`, drives
Claude Code background sessions and messages between them: install all three
only on Claude Code, and record them as skipped (`:-`, § 4) elsewhere.

`pickup-epic`'s usage limits read a snapshot that the user's own status line
script must write (`pickup-epic` § Watchers gives the path and fields).
When installing `pickup-epic`, check for `~/.claude/usage.json`; if it is
missing, tell the user that runs will go without usage limits until their
status line writes it.

Some skills run others, or their scripts: `pr-review` needs `code-craft`;
`pickup-task` needs `pr-review`, `code-craft` and `pr-cleanup`; `pickup-epic`
needs `pickup-task` (its sessions and its `scripts/sync-only.sh`),
`pr-cleanup` and `pr-review`, and pauses for `dream` only when it is
installed; `pickup-epics` needs `pickup-epic`; `dream` needs `pickup-task`,
`code-craft` and `pr-review` (its `scripts/stale_tickets.py`). Install a skill only together with what it needs;
skipping a needed skill skips every skill that needs it.

`beads` is the command reference for one ticket tracker, `bd`. Install it only
when the project in scope (or, for a user install, any project the user works
in) has a `.beads/` folder or `bd` on the `PATH`; ask if unsure. Otherwise
record it as skipped.

`dream` reads a ticket export that the project's tracker skill maps
(`beads` does), runs Python 3 and reads GitHub through `gh`. With no
tracker skill that maps the export, record it as skipped. `pr-review` reads
the same export with Python 3 for its plan drift check; it installs without
one, and says there what to do instead.

A project install is written into the working tree; it is not committed unless
the user asks.

## 3. Check for collisions, and settle names

**Skills.** For each skill under `skills/`, look for an existing skill
of the same name at **both** scopes (user and project): Claude Code resolves a
name clash as user over project, so a user install silently shadows a
project skill of the same name in every repo. If one exists, check whether it is a previous install of this bundle —
the rules block's marker (§ 4) lists the installed skill names. If it is,
replace it. If not, show the user the difference and ask them to pick:

- **Replace** the existing skill with this one.
- **Rename** this bundle's skill (ask for the name; suggest a team or project
  prefix, such as `acme-code-craft`).
- **Skip** this skill.
- **Extend** (`pr-review` and `pr-cleanup` only, when the existing one is
  specific to one project, at either scope): move it to that project's
  skill folder as `<project>-<skill>` and cut it to the project-specific
  parts. This bundle's skill loads any project skill named that way, so a
  request or `/<skill>` still reaches both.

**Renaming touches every reference.** Rewrite all of them in the installed
copies, never in this repository:

- the skill's folder name and its frontmatter `name:`
- references in the other skills (`pr-review` loads `code-craft` and points at
  `code-craft/references/…`; `pickup-task` names both and `pr-cleanup`;
  `pickup-epic` names `pickup-task`, `pickup-epics`, `pr-cleanup`, `pr-review`
  and `dream`; `pickup-epics` names `pickup-epic`;
  `dream` names `pickup-task`, `pickup-epic` and `code-craft`, and its
  `scripts/digest.py` names `pr-review`'s folder; 
  `pickup-task`, `pickup-epic` and `beads` name each other, and `beads` names
  `pickup-epics`, `pr-review`, `code-craft` and `dream`)
- the rules block's § Code structure trigger and its mentions of both skills
- the hooks' `REVIEW_SKILL` / `DESIGN_SKILL` defaults and `SKILL_GUARD_RULES`
  default

Verify with a search over the installed files for the old names; zero hits
outside prose that genuinely means the old name.

**Rules.** Search the target rules file for existing sections covering the
same subjects (tool attribution, code comments, DRY, code structure, commit
granularity, PR descriptions, stale context, applying written rules), by
heading or by content. For each overlap, show the user both versions and ask
whether this bundle's version replaces the existing one, or the existing one
stays and this bundle's section is dropped. Never delete existing rules
without that answer, and never leave two conflicting versions both installed.

## 4. Install the always-on rules

Insert `AGENTS.md.fragment` into the target rules file inside a marker block,
applying any renames from § 3:

```
<!-- code-standards:begin version=<sha> skills=<entry>,<entry>,… source=<path> -->
<installed-copy notice for AGENTS.md.fragment>
…fragment…
<!-- code-standards:end -->
```

The **installed-copy notice** is this one line, with `<bundle path>` the
installed file's path in this repo and `<path>` as in `source=`:

```
<!-- Installed copy of code-standards <bundle path>, from <path>. Never edit it here: change it there, open a PR, then sync with UPDATE.md. -->
```

It is written only at install, never kept in this repo, so a model reading
the file to edit it sees it, and the always-loaded rules carry nothing extra
(the harness strips comments when it loads them).

One `skills=` entry per skill under `skills/`: its bundle name, then
`:<installed name>` if renamed or `:-` if skipped — for example
`code-craft,pr-review:acme-pr-review,pickup-task:-`. `source=` is this repo's
absolute path, and comes last, since it may contain spaces. `UPDATE.md` and
the installed-copy guard read the marker.

- File has no block yet → append the block at the end.
- File has a block → rewrite the begin line with the new `version=`, the
  `skills=` entries the old marker recorded (unless the user asks to change
  them) and `source=`, then replace everything between the markers.
- Sections dropped in § 3 are removed from the inserted copy.

Harness with no skill folder: add one line per skill to the block, after the
§ Code structure section — *"Load `docs/agent-skills/<name>/SKILL.md` when:
\<the skill's frontmatter description\>."*

## 5. Install the skills

Copy `skills/<name>/` to the target skill folder for each skill not skipped,
under its final name, replacing any previous install of it, and add the
installed-copy notice (§ 4) for `skills/<name>/SKILL.md` on the line after
its frontmatter. Then make every skill's `scripts/*.sh` executable, and
run `scripts/diff-shape.sh` once from the target repo (or,
for a user install, from the repo the session is in):

```
bash <installed pr-review>/scripts/diff-shape.sh
```

It must print a `range:` line and per-bucket counts. If the repo's tests,
docs or data files land in the wrong bucket, tell the user which override
(`TEST_RE`, `DOC_RE`, `DATA_RE`, `COMMENT_RE`) would fix it, and record the
value in the rules block for a project install.

## 6. Install the hook (Claude Code only)

Requires `bash` and `jq`; if `jq` is missing, say so and skip this step.

1. Copy every `.sh` file in `hooks/` to the hook folder from § 2; make them
   executable.
2. If either skill was renamed, change the `REVIEW_SKILL` / `DESIGN_SKILL`
   defaults in the installed `review-design-reminder.sh`, and the name in the
   `SKILL_GUARD_RULES` default in the installed `skill-guard.sh`.
3. For each rule in that `SKILL_GUARD_RULES` default whose skill is installed
   at neither scope, ask the user whether to install that skill or drop the
   rule: left in, it denies its files in every session. `cube-css` is not
   part of this bundle, and `code-craft` may have been skipped.
4. Merge `hooks/settings.snippet.json` into the target `settings.json`,
   replacing `<HOOK_DIR>` with the folder — an absolute path for a user
   install, `$CLAUDE_PROJECT_DIR/.claude/hooks/code-standards` for a project
   install. **Append** to existing `PreToolUse` and `UserPromptSubmit`
   arrays; never replace them, and don't add a second copy of an entry that
   is already there.
5. Run the installed `test.sh`. The last line must read `all passed`. For a
   renamed install, run it with the original names
   (`REVIEW_SKILL=pr-review DESIGN_SKILL=code-craft bash test.sh`), since the
   cases use them.

Claude Code's settings file watcher applies the new entries to the running
session, so the hook fires from the next prompt.

## 7. Report

Finish with a table of every piece: what was installed, where, under what
name, and what was replaced, renamed, skipped or dropped. Then name the one
thing the user does next — start a new session for the always-on rules
and skills to load. To uninstall: delete the marker block, the skill folders, the hook
folder, and the hook entries in `settings.json` (`hooks/README.md`
§ Disabling) — the hook entries first, or the guard denies the rest.
