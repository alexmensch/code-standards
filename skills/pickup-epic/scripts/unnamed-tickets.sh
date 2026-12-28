#!/usr/bin/env bash
# Prints each open, undeferred non-epic ticket under an epic, at any depth, whose full ID the run state on stdin does not carry.
# Usage: unnamed-tickets.sh <export.json, in dream's shape> <epic> < <run state>   any failure prints a line and exits 1.

set -uo pipefail

[ $# -eq 2 ] || { echo "usage: unnamed-tickets.sh <export.json> <epic> < <run state>"; exit 1; }
state=$(cat)
[ -n "$state" ] || { echo "empty run state on stdin"; exit 1; }
out=$(jq -nr --arg epic "$2" --rawfile state /dev/stdin '
  input as $all
  | if any($all[]; .id == $epic) then . else error("epic \($epic) is not in the export") end
  | def under: .id as $id | $all[] | select(.parent == $id) | ., under;
  ($state | [scan("[A-Za-z0-9_-]+(?:\\.[A-Za-z0-9_-]+)*")]) as $named
  | $all[] | select(.id == $epic) | under
  | select(.issue_type != "epic" and (.status | IN("closed", "deferred") | not)) | select(.id | IN($named[]) | not)
  | "\(.id)\t\(.title)"' "$1" <<< "$state" 2>&1) || { echo "could not read $2's tickets from $1: $out"; exit 1; }
[ -z "$out" ] || printf '%s\n' "$out"
