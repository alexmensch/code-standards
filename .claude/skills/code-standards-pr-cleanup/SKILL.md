---
name: code-standards-pr-cleanup
description: This repository's extension of the `pr-cleanup` skill — its one gate, and the post-landing step that updates the installed copies of the bundle and tests them. `pr-cleanup` loads it for every landing of a PR in this repository; load it directly only if `pr-cleanup` is already in context without it.
---

# Landing a PR in this repository

Load `pr-cleanup` first if it is not already in context. Each section below
names the `pr-cleanup` section it narrows.

## Bring main in — the gate

`bash hooks/test.sh`, whose last line must read `all passed`.

## Worktree, branches, main — post-landing step

Last, from the main checkout on the pulled `<main>`:

```bash
bash scripts/post-landing.sh
```

It updates the user install to `HEAD` and runs the installed hook tests. Exit
0 with the last line `all passed` is the whole check: file no ticket for it.

Any other outcome is a deviation. `stopped, nothing written` → the install is
untouched: report the listed reasons, and follow `UPDATE.md` § 3 to § 6 for
them once the user says so.
