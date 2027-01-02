#!/usr/bin/env python3
"""Update an install of this bundle to HEAD, in the clean case only (UPDATE.md).

usage: sync-installed.py [--write] [<rules file holding the marker>]
Prints what it would take; --write takes it. Anything needing a person: exit 1, nothing written."""
import re
import subprocess
import sys
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
MARKER = re.compile(r"^<!-- code-standards:begin version=(\S+) skills=(\S*) source=(.*) -->$", re.M)


def git(*args):
    done = subprocess.run(["git", "-C", str(REPO), *args], capture_output=True)
    if done.returncode:
        sys.exit(f"git {' '.join(args)}: {done.stderr.decode().strip()}")
    return done.stdout.decode()


def is_ancestor(older, newer):
    return subprocess.run(["git", "-C", str(REPO), "merge-base", "--is-ancestor", older, newer]).returncode == 0


def read(path):
    return path.read_bytes().decode()


def write(path, text):
    path = path.resolve()
    path.parent.mkdir(parents=True, exist_ok=True)
    mode = 0o755 if path.suffix == ".sh" else path.stat().st_mode & 0o777 if path.exists() else 0o644
    partial = path.with_name(path.name + ".partial")
    partial.write_bytes(text.encode())
    partial.chmod(mode)
    partial.replace(path)


class Notice:
    """The installed-copy notice, as INSTALL.md § 4 words it at one version."""

    def __init__(self, version, source):
        found = re.findall(r"^<!-- .*<bundle path>.*<path>.* -->$", git("show", f"{version}:INSTALL.md"), re.M)
        if len(found) != 1:
            sys.exit(f"{len(found)} installed-copy notices in INSTALL.md at {version}, expected 1")
        self.template, self.source = found[0] + "\n", source

    def line(self, path):
        """None for the files INSTALL.md § 5 adds no notice to."""
        if not re.fullmatch(r"skills/[^/]+/SKILL\.md", path):
            return None
        return self.template.replace("<bundle path>", path).replace("<path>", self.source)

    def installed_form(self, path, text):
        line = self.line(path)
        if line is None:
            return text
        body = text.index("\n---\n", 3) + len("\n---\n")
        return text[:body] + line + "\n" + text[body:]

    def is_unedited(self, path, local, bundled):
        line = self.line(path)
        if line is None:
            return local == bundled
        return bundled in (local.replace(line, "", 1), local.replace(line + "\n", "", 1))


def destination(path, scope, skills):
    """Where a bundle file is installed; None when this install does not hold it."""
    top, _, rest = path.partition("/")
    if top == "hooks":
        if not (scope / "hooks/code-standards").is_dir():
            return None
        return scope / "hooks/code-standards" / rest if path.endswith((".sh", ".json")) else None
    name = rest.split("/")[0]
    return None if skills.get(name) == "-" else scope / "skills" / rest


def plan(old, new, scope, skills, source):
    """(files to write, reasons a person must do it)"""
    take, refused = {}, []
    old_notice, new_notice = Notice(old, source), Notice(new, source)
    changes = git("diff", "--no-renames", "--name-status", "-z", old, new, "--",
                  "skills", "hooks", "AGENTS.md.fragment").split("\0")[:-1]
    for status, path in zip(changes[::2], changes[1::2]):
        if path == "AGENTS.md.fragment":
            refused.append("rules block changed")
            continue
        target = destination(path, scope, skills)
        if target is None:
            continue
        if path.startswith("skills/") and path.split("/")[1] not in skills:
            refused.append("skill not in the marker: " + path)
            continue
        if path.endswith("settings.snippet.json"):
            refused.append("hook settings changed: " + path)
            continue
        if path.startswith("skills/") and not (scope / "skills" / path.split("/")[1]).is_dir():
            refused.append("skill not installed: " + path)
            continue
        if status == "D":
            if target.exists():
                refused.append("removed from the bundle: " + path)
            continue
        incoming = git("show", f"{new}:{path}")
        local = read(target) if target.exists() else None
        if local is not None and new_notice.is_unedited(path, local, incoming):
            continue
        if local is None and status != "A":
            refused.append("missing from the install: " + path)
        elif local is not None and (
                status == "A" or not old_notice.is_unedited(path, local, git("show", f"{old}:{path}"))):
            refused.append("local edit: " + str(target))
        else:
            take[target] = new_notice.installed_form(path, incoming)
    return take, refused


def main(args):
    writing = "--write" in args
    paths = [a for a in args if a != "--write"]
    if len(paths) > 1 or any(p.startswith("-") for p in paths):
        sys.exit(__doc__)
    rules = Path(paths[0]).absolute() if paths else Path.home() / ".claude/CLAUDE.md"
    text = read(rules) if rules.is_file() else ""
    markers = list(MARKER.finditer(text))
    if len(markers) != 1:
        sys.exit(f"{len(markers)} code-standards markers in {rules}: see UPDATE.md § 1")
    old, entries, source = markers[0].groups()
    if Path(source).resolve() != REPO:
        sys.exit(f"{rules} was installed from {source}: run that checkout's copy of this script, "
                 "or, if the repo moved, follow UPDATE.md § 3 to § 6 by hand")
    skills = dict((e.split(":") + [e])[:2] for e in entries.split(",") if e)
    renamed = [f"{name} as {to}" for name, to in skills.items() if to not in (name, "-")]
    if renamed:
        sys.exit("stopped, nothing written: renamed skills: " + ", ".join(renamed))

    new = git("rev-parse", "--short", "HEAD").strip()
    if git("rev-parse", "--verify", old + "^{commit}") == git("rev-parse", "HEAD"):
        print(f"current at {new}")
        return
    if not is_ancestor(old, "HEAD"):
        sys.exit(f"stopped, nothing written: HEAD ({new}) does not contain the installed version {old}")
    scope = rules.parent if rules.parent.name == ".claude" else rules.parent / ".claude"
    take, refused = plan(old, new, scope, skills, source)
    if refused:
        sys.exit("\n".join(["stopped, nothing written; UPDATE.md § 3 to § 6 by hand:", *refused]))
    for target, content in take.items():
        if writing:
            write(target, content)
        print("took" if writing else "would take", target)
    if writing:
        start, end = markers[0].span(1)
        write(rules, text[:start] + new + text[end:])
    print(f"{'synced' if writing else 'would sync'} {old} -> {new}")


main(sys.argv[1:])
