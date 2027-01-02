# Update prompt

Instructions for an AI coding agent updating an existing install of this
bundle. A person starts it with: *"Read `<path-to-this-repo>/UPDATE.md` and
follow it."* No install yet → follow `INSTALL.md` instead.

Local edits to an installed copy are the user's. Never overwrite one without
their answer. Hold the installed-copy guard open while writing, as
`INSTALL.md`'s opening says.

## 1. Find the install

Search both scopes' rules files (`INSTALL.md` § 2) for
`<!-- code-standards:begin`. For each block found, read `version=` (the
bundle commit it was installed from) and `skills=` (`INSTALL.md` § 4 gives
the entry format; an entry with no `:` suffix is installed under its bundle
name). None found → stop and run `INSTALL.md`.

Record the new version: `git -C <this-repo> rev-parse --short HEAD`. Same as
`version=` → report that the install is current and stop.

## 2. Read what changed

`git -C <this-repo> diff <version>..HEAD --stat`, then read every changed
file in full at `HEAD`. Nothing gets installed unread.

## 3. Merge each installed piece three ways

**Run the script first**, from this repo's main checkout:

```bash
python3 scripts/sync-installed.py [--write] [<rules file>]
```

It does § 3 to § 6 for the clean case: every changed file either unedited
since the install or new in an installed skill. Without `--write` it only lists
what it would take; `<rules file>` is the one § 1 found, by default
`~/.claude/CLAUDE.md`. It needs no guard marker. `synced <old> -> <new>` →
run the installed `test.sh`, whose last line must read `all passed`, then
§ 7. It exits non-zero having written nothing when a piece needs a person:
a local edit to a file the bundle changed, a changed rules block or hook
settings, a renamed skill, a skill added, a file removed. Then, or without
Python 3, do § 3 to § 6 by hand.

The pieces: the rules block, each installed skill folder, and the hook
folder. For each, compare three versions, applying the install's own changes
— the marker's renames and the installed-copy notice (`INSTALL.md` § 4) — to
old and new, so they never read as local edits:

- **old** — the bundle at `version=` (`git show <version>:<path>`)
- **local** — the installed copy
- **new** — the bundle at `HEAD`

| old → local | old → new | Action |
| --- | --- | --- |
| unchanged | changed | Take new |
| changed | unchanged | Keep local |
| changed | changed | Show the user both diffs, and ask: keep local, take new, or merge (then show the merged result before writing it) |
| unchanged | unchanged | Nothing to do |

For the rules block, compare section by section, counting the text above the
first heading as one section. A section in old but missing from local is one
the user dropped at install, and stays dropped unless they say otherwise; a
section in new only is new — take it.

## 4. Skills added or removed since the install

- **In `skills/` but not in `skills=`** → new since the install. Run
  `INSTALL.md` § 3's collision check and § 5's copy for it alone.
- **In `skills=` with `:-`** → skipped at install; leave it skipped, unless
  an installed skill needs it (next bullet).
- **Installed, but a skill it needs (`INSTALL.md` § 2) is skipped** — such
  as `pickup-epic` without `pickup-task` → ask: install the needed skill (as
  a new one, above), or skip this one too: remove its installed copy and
  record it `:-`.
- **In `skills=` but no longer in `skills/`** → removed from the bundle. Ask
  before deleting the installed copy.

## 5. Hook (Claude Code only)

After § 3 settles the hook files, delete any installed hook file no longer in
`hooks/` (such as `skill-name.sh`, now `hook-lib.sh`). Then re-run
`INSTALL.md` § 6 steps 2–5: renamed skill defaults, skill-guard rules whose
skill is not installed, the `settings.json` merge (append-only, no duplicate
entries), and `test.sh`, whose last line must read `all passed`.

## 6. Rewrite the marker

Set `version=` to the new commit, `skills=` to the current entries (renames
and skips preserved), and `source=` to this repo's absolute path, last.

## 7. Report

A table of every piece: taken new, kept local, merged, installed, removed, or
unchanged. Then the next step: start a new session for rules and skill
changes to load; hook changes apply from the next prompt.
