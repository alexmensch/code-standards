#!/usr/bin/env bash
# After a landing, from the main checkout: update the user install to HEAD, then test it.

set -euo pipefail

repo="$(cd "$(dirname "$0")/.." && pwd)"
git -C "$repo" merge-base --is-ancestor HEAD origin/main || { echo "HEAD is not on origin/main: nothing synced" >&2; exit 1; }
python3 "$(dirname "$0")/sync-installed.py" --write
bash "$HOME/.claude/hooks/code-standards/test.sh"
