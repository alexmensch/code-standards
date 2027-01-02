# Sourced by this folder's scripts: commit checks, merge-tree and landed squashes, each exiting 2 on a git error.

verify_commits() {
  local ref
  for ref in "$@"; do
    git rev-parse -q --verify "$ref^{commit}" >/dev/null || { echo "not a commit: $ref" >&2; exit 2; }
  done
}

is_ancestor() {
  local s=0
  git merge-base --is-ancestor "$1" "$2" || s=$?
  [ "$s" -le 1 ] || exit 2
  return "$s"
}

# Sets t to the merged tree, or to the conflict listing with status 1.
# merge-tree also exits 1 on a name it cannot resolve: callers verify every ref first, so 1 here is a conflict.
merge_tree() {
  local s=0
  t=$(git merge-tree --write-tree "$@") || s=$?
  [ "$s" -le 1 ] || exit 2
  return "$s"
}

# landed_merges "<revs>" <head>:<squash>... — for each squash in git rev-list <revs>, oldest first, a commit standing for it as the true merge of its head.
# Merged before the base, it lets git find an earlier merge of that head, and any later head built on the squash.
landed_merges() {
  local revs=$1 pr pairs='' landings head squash
  shift
  for pr in "$@"; do
    [[ "$pr" == *:* ]] || { echo "not <head>:<squash>: $pr" >&2; exit 2; }
    verify_commits "${pr%%:*}" "${pr#*:}"
    pairs+="$(git rev-parse "${pr#*:}^{commit}") ${pr%%:*}"$'\n'
  done
  landings=$(git rev-list --topo-order --reverse $revs \
    | awk 'NR==FNR { head[$1] = $2; next } $1 in head { print head[$1], $1 }' <(printf '%s\n' "$pairs") -) || exit 2
  while read -r head squash; do
    [ -n "$head" ] || continue
    git commit-tree "$squash^{tree}" -p "$squash" -p "$head" -m "Land $head" || exit 2
  done <<< "$landings"
}
