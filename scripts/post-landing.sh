#!/usr/bin/env bash
# After a landing, from the main checkout: update the user install to HEAD, then test it.

set -euo pipefail

python3 "$(dirname "$0")/sync-installed.py" --write
bash "$HOME/.claude/hooks/code-standards/test.sh"
