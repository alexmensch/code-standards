#!/usr/bin/env bash
# Merges <base> into HEAD after each landed pre-merged PR, so conflicts a pre-merge resolved stay resolved.
# Usage: sync-base.sh <base> <head>:<squash>...   any order; a squash HEAD holds or <base> lacks is left out. Exit 1 prints the conflicts; any other failure exits 2.

set -euo pipefail

[ $# -ge 2 ] || { echo "usage: sync-base.sh <base> <head>:<squash>..." >&2; exit 2; }
. "$(dirname "${BASH_SOURCE[0]}")/git-lib.sh"
base="$1"
shift
verify_commits "$base"

landed=$(landed_merges "HEAD..$base" "$@") || exit 2

merge_or_stop() { merge_tree "$@" || { printf 'conflicts:\n%s\n' "$t"; exit 1; }; }

at=HEAD
for c in $landed; do
  merge_or_stop "$at" "$c"
  at=$(git commit-tree "$t" -p "$at" -p "$c" -m "Merge $c") || exit 2
done
merge_or_stop "$at" "$base"

sign=$(git config --bool commit.gpgsign | sed -n 's/^true$/-S/p' || true)
c=$(git commit-tree $sign "$t" -p HEAD -p "$base" -m "Merge $base") || exit 2
git merge --ff-only -q "$c" || exit 2
echo "$c"
