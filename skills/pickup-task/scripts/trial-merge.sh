#!/usr/bin/env bash
# Runs a check on a throwaway merge of <head> with each <ref> in turn, in a detached worktree it removes; pushes nothing, moves no ref.
# Usage: trial-merge.sh <head> [<landed head>:<squash>]... <ref>... -- <check command>
# Exit 0 when the check passes, 1 when <head> makes it fail, 2 when it could not run, 3 when it fails without <head> too.
# A file the merge conflicts on stands as <head> has it, and is printed as "not checked: <file>".

set -uo pipefail

usage() { echo "usage: trial-merge.sh <head> [<landed head>:<squash>]... <ref>... -- <check command>" >&2; exit 2; }
refs=() pairs=()
while [ $# -gt 0 ] && [ "$1" != -- ]; do
  case "$1" in *:*) pairs+=("$1") ;; *) refs+=("$1") ;; esac
  shift
done
[ "${#refs[@]}" -ge 2 ] && [ $# -ge 2 ] || usage
shift
check=("$@")
. "$(dirname "${BASH_SOURCE[0]}")/git-lib.sh"
verify_commits "${refs[@]}"
head=$(git rev-parse "${refs[0]}^{commit}") || exit 2

landed=''
[ "${#pairs[@]}" -eq 0 ] || landed=$(landed_merges "${refs[*]}" "${pairs[@]}") || exit 2

# The trial's own writes run no project hook and download no large file; the check inherits neither setting.
quiet_git() { GIT_LFS_SKIP_SMUDGE=1 git -c core.hooksPath=/dev/null "$@"; }

# merge-tree also lists names it invents (a file against a folder) or quotes; those cannot be restored.
held() { local r; for r in "${refs[@]}"; do git cat-file -e "$r:$1" 2>/dev/null && return; done; return 1; }

# run_trial <start> <commit>... — returns as the script exits.
run_trial() (
  local start=$1 at=$1 conflicts='' ref trials wt f
  shift
  for ref; do
    GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=core.quotePath GIT_CONFIG_VALUE_0=false \
      merge_tree --name-only --no-messages "$at" "$ref" || conflicts+=$(tail -n +2 <<< "$t")$'\n'
    at=$(git commit-tree "$(head -1 <<< "$t")" -p "$at" -p "$ref" -m "Trial merge of $ref") || exit 2
  done
  conflicts=$(sort -u <<< "$conflicts" | sed '/^$/d')

  # Inside the main checkout, so the check finds the dependencies installed there in a parent folder.
  trials="$(git worktree list --porcelain | sed -n '1s/^worktree //p')/.claude/worktrees"
  mkdir -p "$trials" && wt=$(mktemp -d "$trials/trial-merge.XXXXXX") || exit 2
  trap 'git worktree remove --force "$wt" 2>/dev/null || rm -rf "$wt"' EXIT
  trap 'exit 2' HUP INT TERM
  quiet_git worktree add -q --detach "$wt" "$at" || exit 2

  while IFS= read -r f; do
    [ -n "$f" ] || continue
    held "$f" || { echo "a conflict on no path a branch holds: $f" >&2; exit 2; }
    if git cat-file -e "$start:$f" 2>/dev/null; then
      quiet_git -C "$wt" --literal-pathspecs checkout -q "$start" -- "$f" || exit 2
    else
      rm -f "$wt/$f" || exit 2
    fi
    echo "not checked: $f"
  done <<< "$conflicts"

  (cd "$wt" && "${check[@]}")
  case $? in
    0) ;;
    126 | 127) echo "the check could not start: ${check[*]}" >&2; exit 2 ;;
    *) exit 1 ;;
  esac
)

run_trial "$head" $landed "${refs[@]:1}"
failed=$?
[ "$failed" -eq 1 ] || exit "$failed"
run_trial "${refs[1]}" $landed "${refs[@]:2}" >/dev/null 2>&1
case $? in
  0) exit 1 ;;
  1) echo "fails without ${refs[0]} too"; exit 3 ;;
  *) echo "could not run it without ${refs[0]}" >&2; exit 2 ;;
esac
