#!/usr/bin/env bash
# Merges <base> into HEAD after each landed pre-merged PR, so conflicts a pre-merge resolved stay resolved.
# Usage: sync-base.sh <base> <head>:<squash>...   any order; a squash HEAD holds or <base> lacks is left out. Exit 1 prints the conflicts; any other failure exits 2.

set -euo pipefail

[ $# -ge 2 ] || { echo "usage: sync-base.sh <base> <head>:<squash>..." >&2; exit 2; }
. "$(dirname "${BASH_SOURCE[0]}")/git-lib.sh"
base="$1"
shift
verify_commits "$base"

for pr in "$@"; do
  [[ "$pr" == *:* ]] || { echo "not <head>:<squash>: $pr" >&2; exit 2; }
  verify_commits "${pr%%:*}" "${pr#*:}"
done
pairs=$(for pr in "$@"; do echo "$(git rev-parse "${pr#*:}^{commit}") ${pr%%:*}"; done)
landings=$(git rev-list --topo-order --reverse "HEAD..$base" \
  | awk 'NR==FNR { head[$1] = $2; next } $1 in head { print head[$1], $1 }' <(echo "$pairs") -) || exit 2

merge_or_stop() { merge_tree "$@" || { printf 'conflicts:\n%s\n' "$t"; exit 1; }; }

at=HEAD
while read -r head squash; do
  [ -n "$head" ] || continue
  # The squash as the true merge it stands for: git then finds the lane's earlier merge of the PR, and any later head built on the squash.
  landed=$(git commit-tree "$squash^{tree}" -p "$squash" -p "$head" -m "Land $head") || exit 2
  merge_or_stop "$at" "$landed"
  at=$(git commit-tree "$t" -p "$at" -p "$landed" -m "Merge $head") || exit 2
done <<< "$landings"
merge_or_stop "$at" "$base"

sign=$(git config --bool commit.gpgsign | sed -n 's/^true$/-S/p' || true)
c=$(git commit-tree $sign "$t" -p HEAD -p "$base" -m "Merge $base") || exit 2
git merge --ff-only -q "$c" || exit 2
echo "$c"
