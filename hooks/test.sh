#!/usr/bin/env bash
# Behavioural tests for the hooks in this folder. Run: bash hooks/test.sh

set -uo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
. "$HERE/hook-lib.sh"
HOOK="$HERE/review-design-reminder.sh"
STATE="$(mktemp -d)"
trap 'rm -rf "$STATE"' EXIT
failures=0

run() { TMPDIR="$STATE" bash "$HOOK" <<< "$1"; }

prompt() {
  run "$(jq -n --arg p "$1" --arg s "${2:-s1}" '{hook_event_name: "UserPromptSubmit", session_id: $s, prompt: $p}')" \
    | jq -r '.hookSpecificOutput.additionalContext // empty' 2>/dev/null
}

skill() {
  run "$(jq -n --arg k "$1" --arg s "${2:-s1}" \
    '{hook_event_name: "PreToolUse", session_id: $s, tool_name: "Skill", tool_input: {skill: $k}}')"
}

check() {
  if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; failures=$((failures + 1)); fi
}

reset() { rm -f "$STATE"/claude-review-design-reminder/*; }

check "silent before a review starts" '[ -z "$(prompt "fix the retry loop")" ]'
reset

check "arms on /pr-review, reminds on that turn" '[[ "$(prompt "/pr-review 610 focus on caching")" == *"code-craft § Design pass"* ]]'
check "reminds on every later turn" '[[ "$(prompt "is there a better way than a regex?")" == *"*enforced by*"* ]]'
reset

check "arms behind leading whitespace" '[ -n "$(prompt "
/pr-review 610")" ]'
reset

check "arms on a scoped slash command" '[ -n "$(prompt "/.claude/worktrees/wt:pr-review 610")" ]'
reset

check "no arm on a mention" '[ -z "$(prompt "please run /pr-review later")" ]'
check "no arm on a longer name" '[ -z "$(prompt "/pr-reviewer 12")" ]'
check "no arm without a slash" '[ -z "$(prompt "pr-review 610")" ]'
check "no arm on a path ending in the name" '[ -z "$(prompt "/Users/me/.claude/skills/pr-review is odd")" ]'
reset

check "a Skill call never blocks" '[ -z "$(skill cube-css)" ] && [ -z "$(skill pr-review)" ]'
reset
skill cube-css >/dev/null
check "a Skill call naming another skill does not arm" '[ -z "$(prompt next)" ]'
skill .claude/worktrees/wt:pr-review >/dev/null
check "a scoped Skill call naming the review skill arms" '[ -n "$(prompt next)" ]'
reset

prompt "/pr-review 610" s1 >/dev/null
check "scoped to its session" '[ -z "$(prompt next s2)" ]'
reset

no_session='{"hook_event_name": "UserPromptSubmit", "prompt": "/pr-review 1"}'
check "silent without a session id" '[ -z "$(run "$no_session")" ]'
check "reminder is one line" '[ "$(prompt "/pr-review 1" | wc -l | tr -d " ")" = 1 ]'
reset

check "renamed skills via env" '[[ "$(REVIEW_SKILL=team-review DESIGN_SKILL=team-craft prompt "/team-review 3")" == *"team-craft § Design pass"* ]]'

SCOPE="$STATE/home/.claude"
mkdir -p "$SCOPE/hooks/code-standards" "$SCOPE/skills/pr-review" "$SCOPE/skills/acme-craft" \
  "$SCOPE/skills/pickup-task" "$SCOPE/skills/other"
cp "$HERE/installed-copy-guard.sh" "$HERE/hook-lib.sh" "$SCOPE/hooks/code-standards/"
GUARD="$SCOPE/hooks/code-standards/installed-copy-guard.sh"
ln -s "$SCOPE/skills" "$STATE/home/linked-skills"
for s in pr-review acme-craft pickup-task other; do echo "body" > "$SCOPE/skills/$s/SKILL.md"; done
RULES="$SCOPE/CLAUDE.md"
cat > "$RULES" <<'EOF'
# Mine — before
<!-- code-standards:begin version=abc skills=code-craft:acme-craft,pr-review,pickup-task:- source=/src/code standards -->
## DRY — inside
<!-- code-standards:end -->
# Mine — after
EOF

guard() { bash "$GUARD" <<< "$1" | jq -r '.hookSpecificOutput.permissionDecisionReason // empty' 2>/dev/null; }
edit() { guard "$(jq -n --arg f "$1" --arg o "$2" '{tool_name: "Edit", tool_input: {file_path: $f, old_string: $o, new_string: "x"}}')"; }
write() { guard "$(jq -n --arg f "$1" --arg c "$2" '{tool_name: "Write", tool_input: {file_path: $f, content: $c}}')"; }

check "guard denies an installed skill, naming the source" \
  '[[ "$(edit "$SCOPE/skills/pr-review/SKILL.md" body)" == *"/src/code standards/skills/pr-review/SKILL.md"* ]]'
check "guard maps a renamed skill to its bundle name" \
  '[[ "$(edit "$SCOPE/skills/acme-craft/SKILL.md" body)" == *"skills/code-craft/SKILL.md"* ]]'
check "guard follows a symlinked path" '[ -n "$(edit "$STATE/home/linked-skills/pr-review/SKILL.md" body)" ]'
check "guard denies a new folder's file through a symlink" \
  '[ -n "$(write "$STATE/home/linked-skills/pr-review/refs/new.md" x)" ]'
check "guard denies a new folder's file through .." '[ -n "$(write "$SCOPE/skills/other/../pr-review/refs/new.md" x)" ]'
ln -s "$SCOPE/skills/pr-review/SKILL.md" "$STATE/home/linked-file.md"
check "guard follows a symlinked file" '[ -n "$(edit "$STATE/home/linked-file.md" body)" ]'
check "guard allows a skipped skill" '[ -z "$(edit "$SCOPE/skills/pickup-task/SKILL.md" body)" ]'
check "guard allows an unrelated skill" '[ -z "$(edit "$SCOPE/skills/other/SKILL.md" body)" ]'
check "guard denies a new file in the hook folder" \
  '[[ "$(write "$SCOPE/hooks/code-standards/new.sh" x)" == *"hooks/new.sh"* ]]'
check "guard denies an edit inside the rules block" '[[ "$(edit "$RULES" "DRY — inside")" == *"AGENTS.md.fragment"* ]]'
check "guard denies an edit spanning the begin marker" '[ -n "$(edit "$RULES" "before
<!-- code")" ]'
check "guard allows an edit outside the rules block" '[ -z "$(edit "$RULES" "Mine — after")" ]'
check "guard allows an edit anchored on the end marker that keeps it" '[ -z "$(guard "$(jq -n --arg f "$RULES" \
  '"'"'{tool_name: "Edit", tool_input: {file_path: $f, old_string: "<!-- code-standards:end -->",
    new_string: "<!-- code-standards:end -->\n## New rule"}}'"'"')")" ]'
check "guard denies a MultiEdit touching the block" '[ -n "$(guard "$(jq -n --arg f "$RULES" \
  '"'"'{tool_name: "MultiEdit", tool_input: {file_path: $f, edits: [{old_string: "Mine — after"}, {old_string: "inside"}]}}'"'"')")" ]'
check "guard allows a Write leaving the block unchanged" \
  '[ -z "$(write "$RULES" "$(sed "s/Mine — after/Changed/" "$RULES")")" ]'
check "guard denies a Write changing the block" '[ -n "$(write "$RULES" "$(sed "s/inside/changed/" "$RULES")")" ]'
check "guard denies a Write dropping the block" '[ -n "$(write "$RULES" "# Mine")" ]'
touch "$SCOPE/hooks/code-standards/.sync-in-progress"
check "guard stands aside during a sync" '[ -z "$(edit "$SCOPE/skills/pr-review/SKILL.md" body)" ]'
touch -t 200001010000 "$SCOPE/hooks/code-standards/.sync-in-progress"
check "guard ignores a stale sync marker" '[ -n "$(edit "$SCOPE/skills/pr-review/SKILL.md" body)" ]'

RULES_BODY="$(cat "$RULES")"
set_rules() { printf '%s\n' "$1" > "$RULES"; }
raw_edit() {
  "${2:-bash}" "$GUARD" 2>&1 <<< "$(jq -n --arg f "$1" '{tool_name: "Edit", tool_input: {file_path: $f, old_string: "body"}}')"
}

set_rules '<!-- code-standards:begin version=abc source=/src -->
x
<!-- code-standards:end -->'
check "guard survives a marker with no skills=, on the system bash" \
  '[ -z "$(raw_edit "$SCOPE/skills/other/SKILL.md" /bin/bash)" ]'

set_rules "Prose quoting <!-- code-standards:end --> and <!-- code-standards:begin skills=other -->.
$RULES_BODY"
check "guard ignores marker text in prose for the block" '[ -n "$(edit "$RULES" "DRY — inside")" ]'
check "guard ignores marker text in prose for skills=" '[ -n "$(edit "$SCOPE/skills/pr-review/SKILL.md" body)" ]'

set_rules "${RULES_BODY/ source=\/src\/code standards/}"
check "guard names the repo generically without source=" \
  '[[ "$(edit "$SCOPE/skills/pr-review/SKILL.md" body)" == *"the code-standards repo/skills/pr-review"* ]]'

set_rules "# No marker here"
check "guard stands aside with no marker" '[ -z "$(edit "$SCOPE/skills/pr-review/SKILL.md" body)" ]'
set_rules "$RULES_BODY"

sh() { guard "$(jq -n --arg c "$1" '{tool_name: "Bash", tool_input: {command: $c}}')"; }
check "guard denies sed -i on an installed skill" \
  '[[ "$(sh "sed -i \"\" s/a/b/ $SCOPE/skills/pr-review/SKILL.md")" == *"skills/pr-review"* ]]'
check "guard denies a redirect into an installed skill" '[ -n "$(sh "echo x > $SCOPE/skills/acme-craft/SKILL.md")" ]'
check "guard denies cp into the hook folder" '[ -n "$(sh "cp a $SCOPE/hooks/code-standards/x.sh")" ]'
check "guard denies a shell write to the rules file" \
  '[[ "$(sh "printf x >> $RULES")" == *"file-edit tools"* ]]'
check "guard matches a \$HOME spelling" \
  '[ -n "$(HOME="$STATE/home" sh "rm \$HOME/.claude/skills/pr-review/SKILL.md")" ]'
check "guard denies removing a whole installed skill folder" \
  '[[ "$(sh "rm -rf $SCOPE/skills/pr-review")" == *"code-standards skills/pr-review."* ]]'
check "guard resolves a relative path against the payload's cwd" '[ -n "$(guard "$(jq -n --arg d "$SCOPE/skills" \
  '"'"'{tool_name: "Bash", cwd: $d, tool_input: {command: "rm pr-review/SKILL.md"}}'"'"')")" ]'
check "guard allows reading an installed skill" '[ -z "$(sh "grep -n x $SCOPE/skills/pr-review/SKILL.md 2>/dev/null")" ]'
check "guard allows discarding output to /dev/null" '[ -z "$(sh "cat $SCOPE/skills/pr-review/SKILL.md >/dev/null")" ]'
check "guard allows writes elsewhere" '[ -z "$(sh "sed -i \"\" s/a/b/ $SCOPE/skills/other/SKILL.md")" ]'
usage_watcher="p=\${TMPDIR:-/tmp}/pickup-epic-e-usage.pid; echo \$\$ > \"\$p\"
mine() { [ \"\$(cat \"\$p\" 2>/dev/null)\" = \"\$\$\" ]; }
trap 'mine && rm -f \"\$p\"' EXIT
while sleep 60; do
  mine || exit 0
  v=\$(bash $SCOPE/skills/pr-review/scripts/usage-check.sh normal)
  [ -z \"\$v\" ] || { echo \"usage \$v\"; exit 0; }
done"
check "guard allows the usage watcher running an installed script" '[ -z "$(sh "$usage_watcher")" ]'
check "guard allows copying from an installed path" '[ -z "$(sh "cp -f $SCOPE/skills/pr-review/SKILL.md $STATE/copy.md")" ]'
check "guard allows listing an installed folder into a file" '[ -z "$(sh "ls $SCOPE/skills/pr-review/ > $STATE/ls.txt")" ]'
check "guard allows appending an installed file elsewhere" '[ -z "$(sh "cat $SCOPE/skills/pr-review/SKILL.md>>$STATE/all.md 2>&1")" ]'
check "guard denies cp into an installed skill" '[ -n "$(sh "cp $STATE/copy.md $SCOPE/skills/pr-review/SKILL.md")" ]'
check "guard denies cp -t into an installed skill" '[ -n "$(sh "cp -t $SCOPE/skills/pr-review/ $STATE/copy.md")" ]'
check "guard denies moving an installed file away" '[ -n "$(sh "mv $SCOPE/skills/pr-review/SKILL.md $STATE/moved.md")" ]'
check "guard denies tee into an installed skill" '[ -n "$(sh "echo x | tee -a $SCOPE/skills/pr-review/SKILL.md")" ]'
check "guard denies a glued redirect into an installed skill" '[ -n "$(sh "echo x>$SCOPE/skills/pr-review/SKILL.md")" ]'
check "guard allows a write command's name as a read's argument" '[ -z "$(sh "grep -n rm $SCOPE/skills/pr-review/SKILL.md")" ]'
check "guard denies a write command behind sudo with an option argument" \
  '[ -n "$(sh "sudo -u root rm $SCOPE/skills/pr-review/SKILL.md")" ]'
check "guard denies a write command behind env and an assignment" '[ -n "$(sh "env FOO=1 rm $SCOPE/skills/pr-review/SKILL.md")" ]'
check "guard denies a write command behind an assignment" '[ -n "$(sh "LC_ALL=C sed -i s/a/b/ $SCOPE/skills/pr-review/SKILL.md")" ]'
check "guard denies find -delete in an installed skill" '[ -n "$(sh "find $SCOPE/skills/pr-review -name x -delete")" ]'
check "guard denies find -exec rm in an installed skill" '[ -n "$(sh "find $SCOPE/skills/pr-review -exec rm {} +")" ]'
check "guard allows find -exec grep in an installed skill" \
  '[ -z "$(sh "find $SCOPE/skills/pr-review -name \"*.md\" -exec grep -l x {} \\; > $STATE/found")" ]'
check "guard allows a quoted pipe in a read" '[ -z "$(sh "grep -E '"'"'a|tee'"'"' $SCOPE/skills/pr-review/SKILL.md")" ]'
check "guard allows a quoted > in a read" '[ -z "$(sh "grep -n \"> \" $SCOPE/skills/pr-review/SKILL.md")" ]'
check "guard denies a redirect to a quoted installed path" '[ -n "$(sh "echo x >\"$SCOPE/skills/pr-review/SKILL.md\"")" ]'
check "guard denies a >&file redirect into an installed skill" '[ -n "$(sh "echo x >&$SCOPE/skills/pr-review/SKILL.md")" ]'
check "guard denies a write command behind a prefix" '[ -n "$(sh "ls | xargs rm -f $SCOPE/skills/pr-review/SKILL.md")" ]'
check "guard allows sed without -i on an installed skill" '[ -z "$(sh "sed -n 1p $SCOPE/skills/pr-review/SKILL.md > $STATE/x")" ]'

check "guard reads NotebookEdit's path" '[ -n "$(guard "$(jq -n --arg f "$SCOPE/skills/pr-review/n.ipynb" \
  '"'"'{tool_name: "NotebookEdit", tool_input: {notebook_path: $f}}'"'"')")" ]'

SG="$HERE/skill-guard.sh"
SG_RULES='cube-css *.scss *.css
code-craft *.ts *.sh'
sg() { TMPDIR="$STATE" SKILL_GUARD_RULES="$SG_RULES" bash "$SG" <<< "$1"; }
sg_reason() { sg "$1" | jq -r '.hookSpecificOutput.permissionDecisionReason // empty' 2>/dev/null; }
sg_skill() { sg "$(jq -n --arg k "$1" --arg s "${2:-s1}" '{session_id: $s, tool_name: "Skill", tool_input: {skill: $k}}')"; }
sg_edit() {
  sg_reason "$(jq -n --arg f "$1" --arg s "${2:-s1}" --arg t "${3:-Edit}" \
    '{session_id: $s, tool_name: $t, tool_input: {file_path: $f}}')"
}

check "skill guard denies a stylesheet edit before its skill" '[[ "$(sg_edit /r/site.scss)" == *"invoke the cube-css skill"* ]]'
check "skill guard denies a code edit before its skill" '[[ "$(sg_edit /r/a.sh)" == *"code-craft"* ]]'
check "skill guard passes a file no rule names" '[ -z "$(sg_edit /r/README.md)" ]'
check "skill guard denies Write and MultiEdit" '[ -n "$(sg_edit /r/a.css s1 Write)" ] && [ -n "$(sg_edit /r/a.css s1 MultiEdit)" ]'
check "skill guard reads NotebookEdit's path" '[ -n "$(sg_reason "$(jq -n '"'"'{session_id: "s1", tool_name: "NotebookEdit",
  tool_input: {notebook_path: "/r/n.ts"}}'"'"')")" ]'
check "skill guard never blocks a Skill call" '[ -z "$(sg_skill pr-review)" ]'
check "skill guard: another skill does not arm" '[ -n "$(sg_edit /r/a.css)" ]'
sg_skill cube-css >/dev/null
check "skill guard allows the edit once its skill is invoked" '[ -z "$(sg_edit /r/a.css)" ]'
check "skill guard arming is per skill" '[ -n "$(sg_edit /r/a.ts)" ]'
check "skill guard arming is per session" '[ -n "$(sg_edit /r/a.css s2)" ]'
sg_skill .claude/worktrees/wt:code-craft s2 >/dev/null
check "skill guard arms on a scoped name" '[ -z "$(sg_edit /r/a.ts s2)" ]'
sg_skill plugin:code-crafty s3 >/dev/null
check "skill guard does not arm on a longer name" '[ -n "$(sg_edit /r/a.ts s3)" ]'
fallback="$(sg_edit /r/a.css s4 | sed -n 's/.*`touch \([^`]*\)`.*/\1/p')"
touch "$fallback"
check "skill guard honours the fallback marker it names" '[ -n "$fallback" ] && [ -z "$(sg_edit /r/a.css s4)" ]'
no_session='{"tool_name": "Edit", "tool_input": {"file_path": "/r/a.css"}}'
check "skill guard refuses a guarded edit without a session id" 'sg "$no_session" >/dev/null 2>&1; [ $? -eq 2 ]'
no_session_md='{"tool_name": "Edit", "tool_input": {"file_path": "/r/x.md"}}'
check "skill guard passes an unguarded edit without a session id" 'sg "$no_session_md" >/dev/null 2>&1'
sg_agent() {
  sg "$(jq -n --arg t "$1" --arg a "$2" --arg f "$3" \
    '{session_id: "a1", agent_id: $a, tool_name: $t, tool_input: {skill: $f, file_path: $f}}')"
}
sg_agent Skill sub1 cube-css >/dev/null
check "skill guard: a subagent's arming stays its own" \
  '[ -z "$(sg_agent Edit sub1 /r/a.css)" ] && [ -n "$(sg_edit /r/a.css a1)" ] && [ -n "$(sg_agent Edit sub2 /r/a.css)" ]'
sg_skill cube-css a1 >/dev/null
check "skill guard: the parent's arming does not reach a subagent" '[ -n "$(sg_agent Edit sub3 /r/a.css)" ]'

sg_prompt() {
  TMPDIR="$STATE" SKILL_GUARD_RULES="$SG_RULES" bash "$SG" prompt <<< \
    "$(jq -n --arg p "$1" --arg s "$2" '{hook_event_name: "UserPromptSubmit", session_id: $s, prompt: $p}')"
}
check "skill guard is silent on a prompt" '[ -z "$(sg_prompt "/cube-css tidy the header" p1)" ]'
check "skill guard arms on a slash command" '[ -z "$(sg_edit /r/a.css p1)" ]'
sg_prompt "/.claude/worktrees/wt:code-craft" p2 >/dev/null
check "skill guard arms on a scoped slash command" '[ -z "$(sg_edit /r/a.ts p2)" ]'
sg_prompt "load /cube-css first" p3 >/dev/null
check "skill guard does not arm on a mid-prompt mention" '[ -n "$(sg_edit /r/a.css p3)" ]'

mkdir -p "$STATE/nojq"
ln -s "$(command -v dirname)" "$STATE/nojq/dirname"
check "skill guard fails closed without jq" \
  'PATH="$STATE/nojq" TMPDIR="$STATE" "$BASH" "$SG" <<< "$no_session_md" 2>/dev/null; [ $? -eq 2 ]'
check "skill guard never refuses a prompt without jq" 'PATH="$STATE/nojq" TMPDIR="$STATE" "$BASH" "$SG" prompt <<< "{}"'
default_edit() { TMPDIR="$STATE" bash "$SG" <<< "{\"session_id\": \"d\", \"tool_name\": \"Edit\", \"tool_input\": {\"file_path\": \"$1\"}}"; }
check "skill guard default rules parse" '[ -n "$(default_edit /r/a.scss)$(default_edit /r/a.py)" ]'

SB_FILES="a b c d e"
REPOS="$STATE/repos"
g() { git -C "$repo" "$@"; }
new_repo() {
  repo="$REPOS/$1"
  git init -q -b main "$repo"
  g config user.name t && g config user.email t@t && g config commit.gpgsign false
  put a=0 b=0 c=0 d=0 e=0
}
put() {
  local kv
  for kv in "$@"; do printf '%s\n' "${kv#*=}" > "$repo/${kv%%=*}"; done
  g add -A && g commit -qm "$*"
}
branch() { g switch -q -c "$1" "${2:-HEAD}"; }
on() { g switch -q "$1"; }
merge() { g merge -q --no-edit "$1" >/dev/null; }
# land <pr> <file=text>... — main's squash of <pr>, tagged <pr>-squash.
land() { on main; put "${@:2}"; g commit -q --amend -m "squash of $1"; g tag "$1-squash"; }

# Each history leaves the lane checked out.
h_revert() {
  new_repo revert; branch lane; put c=L
  branch M main; put a=M
  land M a=M; on lane
}
h_single() {
  new_repo single; branch lane; put a=L c=L
  branch M main; put a=Me
  on lane; merge M || put a=LMe
  on M; put b=Mf
  land M a=Me b=Mf; on lane
}
h_crisscross() {
  new_repo crisscross; branch lane; put c=L
  branch M main; put a=M1
  on main; put d=X
  on lane; merge M; merge main; put a=LM1 d=LX
  on M; merge main; put b=Mf
  land M a=M1 b=Mf; put e=U; on lane
}
h_two_landed() {
  new_repo two-landed; branch lane; put c=L
  branch P main; put a=Pe
  branch M main; put b=Me
  on lane; merge P; merge M
  on P; put a=Pf
  land P a=Pf
  on M; put b=Mf; merge main
  land M b=Mf; on lane
}
h_synced_head() {
  new_repo synced-head; branch lane; put a=L c=L
  branch P main; put a=P
  branch M main; put b=Me
  on lane; merge P || put a=LP; merge M
  land P a=P
  on M; merge main; put b=Mf
  land M b=Mf; on lane
}
h_unmerged() {
  new_repo unmerged; branch lane; put c=L
  branch P main; put a=P
  on lane; merge P; g revert --no-edit -m 1 HEAD
  land P a=P; on lane
}
h_remerged() { h_unmerged; g revert --no-edit HEAD; }
h_synced_head_clash() { h_synced_head; on main; put c=X; on lane; }

# sync_new <pr>... — the script, given each PR's head and squash.
sync_new() { sync_onto main "$@"; }
sync_premerge() { sync_onto M "$@"; }
merge_plain() { git merge -q --no-edit "$1"; }
sync_behind() { sync_onto P-squash "$@"; }
sync_onto() { local pr pairs=(); for pr in "${@:2}"; do pairs+=("$pr:$pr-squash"); done; bash "$sync_base" "$1" "${pairs[@]}"; }
sync_unsignable() { git config commit.gpgsign true && git config gpg.program false && sync_new "$@"; }
sync_from() { local t; t=$(git merge-tree --write-tree --merge-base="$1" HEAD main) \
  && git merge --ff-only -q "$(git commit-tree "$t" -p HEAD -p main -m m)"; }
sync_18() { sync_from "${!#}"; }
sync_24() { sync_from "$(git merge-base HEAD "${!#}")"; }

# outcome <recipe> <history> <head>... — the lane's files after the sync, or how it failed.
outcome() (
  export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
  local recipe=$1 history=$2 f s
  shift 2
  rm -rf "$REPOS"
  "$history" >/dev/null 2>&1
  cd "$repo"
  "$recipe" "$@" >/dev/null 2>&1; s=$?
  case $s in
    0) for f in $SB_FILES; do printf '%s=%s ' "$f" "$(git show "HEAD:$f")"; done ;;
    1) echo conflict ;;
    *) echo "error $s" ;;
  esac
)

unclosed_fence() {
  awk '/^[[:space:]]*```/ { rest = $0; sub(/^[[:space:]]*```/, "", rest)
         if (!open) open = FNR; else if (rest ~ /^[[:space:]]*$/) open = 0 }
       END { if (open) print FILENAME ":" open ": code fence never closed" }' "$1"
}
printf '```bash\nx\n``` text after the fence\nprose\n' > "$STATE/unclosed.md"
check "fence check flags a closer with text after it" '[ -n "$(unclosed_fence "$STATE/unclosed.md")" ]'

# bundle_skill_bodies <hook_dir> — the bundle's SKILL.md files: the repo's skills/ and .claude/skills/, else the installed
# skills carrying INSTALL.md's installed-copy notice (change the pattern with that notice).
bundle_skill_bodies() {
  local repo own installed
  repo="$(cd "$1/.." && pwd)/skills"
  own="${repo%/skills}/.claude/skills"
  installed="$(install_scope "$1")/skills"
  if compgen -G "$repo/*/SKILL.md" >/dev/null; then
    printf '%s\n' "$repo"/*/SKILL.md
    ! compgen -G "$own/*/SKILL.md"
  elif ! { compgen -G "$installed/*/SKILL.md" >/dev/null \
           && grep -l '^<!-- Installed copy of code-standards skills/' "$installed"/*/SKILL.md; }; then
    echo "no SKILL.md under $repo, nor one carrying the installed-copy notice under $installed" >&2
    return 1
  fi
}

LAYOUT="$STATE/layout/.claude"
mkdir -p "$LAYOUT/hooks/code-standards" "$LAYOUT/skills/ours" "$LAYOUT/skills/theirs"
printf -- '---\nname: ours\n---\n<!-- Installed copy of code-standards skills/ours/SKILL.md, from /src. -->\n' \
  > "$LAYOUT/skills/ours/SKILL.md"
printf -- '---\nname: theirs\n---\n' > "$LAYOUT/skills/theirs/SKILL.md"
check "installed, only skills carrying the installed-copy notice are the bundle's" \
  '[ "$(bundle_skill_bodies "$LAYOUT/hooks/code-standards")" = "$(cd "$LAYOUT" && pwd -P)/skills/ours/SKILL.md" ]'
mkdir -p "$LAYOUT/repo/hooks" "$LAYOUT/repo/skills/mine"
echo body > "$LAYOUT/repo/skills/mine/SKILL.md"
check "the repo layout wins over an installed one" \
  '[ "$(bundle_skill_bodies "$LAYOUT/repo/hooks")" = "$LAYOUT/repo/skills/mine/SKILL.md" ]'
mkdir -p "$LAYOUT/repo/.claude/skills/own" && echo body > "$LAYOUT/repo/.claude/skills/own/SKILL.md"
check "the repo's own .claude/skills are checked with the bundle's" \
  '[[ "$(bundle_skill_bodies "$LAYOUT/repo/hooks")" == *"/repo/.claude/skills/own/SKILL.md" ]]'
mkdir -p "$STATE/bare/.claude/hooks/code-standards"
check "no skills found fails, naming both places" '! bundle_skill_bodies "$STATE/bare/.claude/hooks/code-standards" >/dev/null 2>&1 \
  && [[ "$(bundle_skill_bodies "$STATE/bare/.claude/hooks/code-standards" 2>&1)" == *"hooks/skills, nor"*"/.claude/skills" ]]'

bodies="$(bundle_skill_bodies "$HERE")"
first_body="${bodies%%$'\n'*}"
check "the bundle's SKILL.md files are found ($(grep -c . <<< "$bodies")${bodies:+ in ${first_body%/*/SKILL.md}})" \
  '[ -n "$bodies" ]'

if [ -n "$bodies" ]; then
  loader_substitutes='\$([0-9]+([^A-Za-z0-9_]|$)|ARGUMENTS)'
  substituted="$(while read -r b; do grep -nHE "$loader_substitutes" "$b"; done <<< "$bodies")"
  check "no skill body holds text the skill loader substitutes" '[ -z "$substituted" ] || { echo "$substituted"; false; }'

  unclosed="$(while read -r b; do find "${b%/SKILL.md}" -name '*.md'; done <<< "$bodies" \
    | while read -r f; do unclosed_fence "$f"; done)"
  check "every code fence in the skills is closed" '[ -z "$unclosed" ] || { echo "$unclosed"; false; }'
fi

# bundle_scripts <skill> — that bundle skill's scripts folder, empty when it is not installed.
bundle_scripts() {
  while read -r b; do
    if [[ "$b" == */$1/SKILL.md ]] || grep -q "^<!-- Installed copy of code-standards skills/$1/SKILL.md" "$b"; then
      echo "${b%/SKILL.md}/scripts"
    fi
  done <<< "$bodies"
}

sync_source="$HERE/../scripts/sync-installed.py"
if [ -f "$sync_source" ]; then
  SI="$STATE/sync-installed"; BUNDLE="$SI/bundle"; INSTALL="$SI/home/.claude"
  mkdir -p "$BUNDLE/scripts" "$BUNDLE/hooks" "$BUNDLE/skills/one/scripts" "$BUNDLE/skills/skipped" "$INSTALL"
  BUNDLE="$(cd "$BUNDLE" && pwd -P)"
  cp "$sync_source" "$HERE/../scripts/post-landing.sh" "$BUNDLE/scripts/"
  bundle_git() { git -C "$BUNDLE" -c user.name=t -c user.email=t@t -c commit.gpgsign=false "$@"; }
  bundle_commit() { bundle_git add -A && bundle_git commit -qm "$1" && bundle_git rev-parse --short HEAD; }
  one_notice="<!-- Installed copy of code-standards skills/one/SKILL.md, from $BUNDLE. Never edit it here: change it there, open a PR, then sync with UPDATE.md. -->"
  git init -q -b main "$BUNDLE"
  printf -- '---\nname: one\n---\n\n# One\n' > "$BUNDLE/skills/one/SKILL.md"
  echo 'echo 1' > "$BUNDLE/skills/one/scripts/run.sh"
  echo body > "$BUNDLE/skills/skipped/SKILL.md"
  echo 'echo lib' > "$BUNDLE/hooks/lib.sh"
  echo docs > "$BUNDLE/hooks/README.md"
  echo '{}' > "$BUNDLE/hooks/settings.snippet.json"
  echo rule > "$BUNDLE/AGENTS.md.fragment"
  cp "$HERE/../INSTALL.md" "$BUNDLE/"
  base=$(bundle_commit base)
  # fresh_install — the install as it stood at $base, the bundle back at $base.
  fresh_install() {
    bundle_git reset -q --hard "$base"
    rm -rf "$INSTALL" && mkdir -p "$INSTALL/skills/one/scripts" "$INSTALL/hooks/code-standards"
    printf -- '---\nname: one\n---\n%s\n\n\n# One\n' "$one_notice" > "$INSTALL/skills/one/SKILL.md"
    cp "$BUNDLE/skills/one/scripts/run.sh" "$INSTALL/skills/one/scripts/"
    cp "$BUNDLE/hooks/lib.sh" "$INSTALL/hooks/code-standards/"
    printf '# Mine\n<!-- code-standards:begin version=%s skills=one,skipped:- source=%s -->\nrule\n<!-- code-standards:end -->\n' \
      "$base" "$BUNDLE" > "$INSTALL/CLAUDE.md"
  }
  change_bundle() {
    printf -- '---\nname: one\n---\n\n# One, changed\n' > "$BUNDLE/skills/one/SKILL.md"
    echo 'echo new' > "$BUNDLE/skills/one/scripts/new.sh"
    echo 'echo lib 2' > "$BUNDLE/hooks/lib.sh"
    echo docs 2 > "$BUNDLE/hooks/README.md"
    echo body 2 > "$BUNDLE/skills/skipped/SKILL.md"
  }
  sync_installed() { HOME="$SI/home" python3 -I "$BUNDLE/scripts/sync-installed.py" "$@" 2>&1; }
  install_sum() { find "$INSTALL" -type f -exec cksum {} + | sort; }
  # refuses <reason> — the sync fails for that reason and leaves every installed file as it was.
  refuses() {
    local before out
    before="$(install_sum)"
    ! out="$(sync_installed --write)" && [[ "$out" == *"nothing written"*"$1"* ]] && [ "$(install_sum)" = "$before" ]
  }

  fresh_install; change_bundle; new=$(bundle_commit change)
  before="$(install_sum)"
  check "sync-installed: without --write it lists the files and writes none" \
    '[[ "$(sync_installed)" == *"would take $INSTALL/skills/one/SKILL.md"* ]] && [ "$(install_sum)" = "$before" ]'
  check "sync-installed: a clean sync succeeds" 'sync_installed --write >/dev/null'
  check "sync-installed: a clean sync takes the skill, its notice kept" \
    '[ "$(cat "$INSTALL/skills/one/SKILL.md")" = "$(printf -- "---\nname: one\n---\n%s\n\n\n# One, changed" "$one_notice")" ]'
  check "sync-installed: a clean sync takes a new script, executable, and the hook" \
    '[ -x "$INSTALL/skills/one/scripts/new.sh" ] && [ "$(cat "$INSTALL/hooks/code-standards/lib.sh")" = "echo lib 2" ]'
  check "sync-installed: a skipped skill and the hooks' README stay out" \
    '[ ! -e "$INSTALL/skills/skipped" ] && [ ! -e "$INSTALL/hooks/code-standards/README.md" ]'
  check "sync-installed: the marker names the new version, the rest of the rules file untouched" \
    '[ "$(cat "$INSTALL/CLAUDE.md")" = "$(printf "# Mine\n<!-- code-standards:begin version=%s skills=one,skipped:- source=%s -->\nrule\n<!-- code-standards:end -->" "$new" "$BUNDLE")" ]'
  check "sync-installed: a second run finds nothing to do" '[ "$(sync_installed --write)" = "current at $new" ]'

  fresh_install; change_bundle; bundle_commit change >/dev/null
  cp "$BUNDLE/hooks/lib.sh" "$INSTALL/hooks/code-standards/"
  check "sync-installed: a sync cut off midway finishes on the next run" \
    'sync_installed --write >/dev/null && [[ "$(sync_installed)" == "current at"* ]]'

  fresh_install; change_bundle; bundle_commit change >/dev/null
  echo mine >> "$INSTALL/hooks/code-standards/lib.sh"
  check "sync-installed: a local edit to a script is refused, nothing written" 'refuses "local edit: $INSTALL/hooks/code-standards/lib.sh"'
  fresh_install; change_bundle; bundle_commit change >/dev/null
  echo mine >> "$INSTALL/skills/one/SKILL.md"
  check "sync-installed: a local edit to a skill is refused, nothing written" 'refuses "local edit: $INSTALL/skills/one/SKILL.md"'

  fresh_install; change_bundle
  sed "s/Never edit it here:/Do not edit this copy:/" "$HERE/../INSTALL.md" > "$BUNDLE/INSTALL.md"; bundle_commit reworded >/dev/null
  check "sync-installed: a notice INSTALL.md rewords is taken, never read as a local edit" \
    'sync_installed --write >/dev/null && grep -q "^<!-- Installed copy .* Do not edit this copy:" "$INSTALL/skills/one/SKILL.md"'
  fresh_install; change_bundle; sed "/<bundle path>/d" "$HERE/../INSTALL.md" > "$BUNDLE/INSTALL.md"; bundle_commit unworded >/dev/null
  before="$(install_sum)"
  check "sync-installed: no notice in INSTALL.md is an error, nothing written" \
    '! sync_installed --write >/dev/null && [ "$(install_sum)" = "$before" ]'
  fresh_install; change_bundle; bundle_commit change >/dev/null
  ln -s "$BUNDLE" "$SI/linked"
  for f in CLAUDE.md skills/one/SKILL.md; do
    sed "s#$BUNDLE#$SI/linked#" "$INSTALL/$f" > "$SI/relinked" && cp "$SI/relinked" "$INSTALL/$f"
  done
  check "sync-installed: an install whose source= is a symlink to the bundle syncs" \
    'sync_installed --write >/dev/null && grep -q "from $SI/linked\. " "$INSTALL/skills/one/SKILL.md"'

  fresh_install; change_bundle; echo "echo more" > "$BUNDLE/hooks/more.sh"; echo "{}" > "$BUNDLE/hooks/settings.snippet.json"; bundle_commit hooks >/dev/null
  rm -rf "$INSTALL/hooks"
  check "sync-installed: an install without the hooks syncs and gains none" \
    'sync_installed --write >/dev/null && [ ! -e "$INSTALL/hooks" ]'
  fresh_install; echo "echo new" > "$BUNDLE/skills/one/scripts/new.sh"; bundle_commit added >/dev/null
  rm -rf "$INSTALL/skills/one"
  check "sync-installed: a listed skill with no installed folder is refused, nothing written" 'refuses "skill not installed"'

  fresh_install; change_bundle; bundle_commit change >/dev/null
  mv "$INSTALL/CLAUDE.md" "$SI/dotfile.md" && ln -s "$SI/dotfile.md" "$INSTALL/CLAUDE.md"
  check "sync-installed: a symlinked rules file given by path keeps its own folder as the scope" \
    'sync_installed --write "$INSTALL/CLAUDE.md" >/dev/null && grep -q changed "$INSTALL/skills/one/SKILL.md" && [ -L "$INSTALL/CLAUDE.md" ]'

  fresh_install; change_bundle; newer=$(bundle_commit change); fresh_install
  sed "s/version=$base/version=$newer/" "$INSTALL/CLAUDE.md" > "$SI/rules" && cp "$SI/rules" "$INSTALL/CLAUDE.md"
  check "sync-installed: a HEAD behind the installed version is refused, nothing written" 'refuses "does not contain the installed version"'

  fresh_install; change_bundle; bundle_commit change >/dev/null; rm "$INSTALL/hooks/code-standards/lib.sh"
  check "sync-installed: a file missing from the install is refused, nothing written" 'refuses "missing from the install"'
  fresh_install; change_bundle; bundle_commit change >/dev/null
  cat "$INSTALL/CLAUDE.md" "$INSTALL/CLAUDE.md" > "$SI/twice"; echo none > "$SI/unmarked"
  check "sync-installed: a rules file with no marker, or two, is an error" \
    '! out="$(sync_installed "$SI/twice")" && [[ "$out" == "2 code-standards markers"* ]] \
      && ! out="$(sync_installed "$SI/unmarked")" && [[ "$out" == "0 code-standards markers"* ]]'
  mkdir -p "$SI/project" && mv "$INSTALL" "$SI/project/.claude" && mv "$SI/project/.claude/CLAUDE.md" "$SI/project/"
  check "sync-installed: a project's rules file syncs the .claude folder beside it" \
    'sync_installed --write "$SI/project/CLAUDE.md" >/dev/null && grep -q changed "$SI/project/.claude/skills/one/SKILL.md"'

  post_landing() { HOME="$SI/home" bash "$BUNDLE/scripts/post-landing.sh" 2>&1; }
  landed() { bundle_git update-ref refs/remotes/origin/main HEAD; echo "echo tests ran" > "$INSTALL/hooks/code-standards/test.sh"; }
  fresh_install; change_bundle; bundle_commit change >/dev/null; landed
  check "post-landing: syncs, then runs the installed tests" '[[ "$(post_landing)" == *"synced "*"tests ran" ]]'
  fresh_install; change_bundle; bundle_commit change >/dev/null; landed
  echo mine >> "$INSTALL/hooks/code-standards/lib.sh"
  check "post-landing: a refused sync fails before the tests" \
    '! out="$(post_landing)" && [[ "$out" == *"local edit"* && "$out" != *"tests ran"* ]]'
  fresh_install; landed; change_bundle; bundle_commit unlanded >/dev/null
  before="$(install_sum)"
  check "post-landing: a HEAD not on origin/main is refused, nothing written" \
    '! out="$(post_landing)" && [[ "$out" == *"not on origin/main"* ]] && [ "$(install_sum)" = "$before" ]'

  fresh_install; change_bundle; echo rule 2 > "$BUNDLE/AGENTS.md.fragment"; bundle_commit rules >/dev/null
  check "sync-installed: a changed rules block is refused, nothing written" 'refuses "rules block changed"'
  fresh_install; change_bundle; echo '{"a": 1}' > "$BUNDLE/hooks/settings.snippet.json"; bundle_commit settings >/dev/null
  check "sync-installed: changed hook settings are refused, nothing written" 'refuses "hook settings changed"'
  fresh_install; change_bundle; rm "$BUNDLE/skills/one/scripts/run.sh"; bundle_commit removal >/dev/null
  check "sync-installed: a file removed from the bundle is refused, nothing written" 'refuses "removed from the bundle"'
  fresh_install; change_bundle; mkdir "$BUNDLE/skills/two"; echo body > "$BUNDLE/skills/two/SKILL.md"; bundle_commit two >/dev/null
  check "sync-installed: a skill the marker does not list is refused, nothing written" 'refuses "skill not in the marker"'
  fresh_install; change_bundle; bundle_commit change >/dev/null
  sed "s/skills=one,/skills=one:acme-one,/" "$INSTALL/CLAUDE.md" > "$SI/rules" && cp "$SI/rules" "$INSTALL/CLAUDE.md"
  check "sync-installed: a renamed skill is refused, nothing written" 'refuses "renamed skills: one as acme-one"'
  fresh_install; change_bundle; bundle_commit change >/dev/null
  sed "s/ source=.* -->/ source=\/elsewhere -->/" "$INSTALL/CLAUDE.md" > "$SI/rules" && cp "$SI/rules" "$INSTALL/CLAUDE.md"
  before="$(install_sum)"
  check "sync-installed: an install from another checkout is refused, naming both ways on, nothing written" \
    '! out="$(sync_installed --write)" && [[ "$out" == *"installed from /elsewhere"*"if the repo moved"* ]] && [ "$(install_sum)" = "$before" ]'
else
  echo "skip sync-installed: the script stays in the bundle's repo"
fi

pickup_task="$(bundle_scripts pickup-task)"
sync_base="${pickup_task:+$pickup_task/sync-base.sh}"
if [ -n "$sync_base" ]; then
  check "sync-base: a lane without the landed head keeps it" \
    '[ "$(outcome sync_new h_revert M)" = "a=M b=0 c=L d=0 e=0 " ]'
  check "sync-base: the #18 recipe reverts it silently" '[ "$(outcome sync_18 h_revert M)" = "a=0 b=0 c=L d=0 e=0 " ]'
  check "sync-base: a pre-merge's resolution stands" \
    '[ "$(outcome sync_new h_single M)" = "a=LMe b=Mf c=L d=0 e=0 " ]'
  check "sync-base: criss-cross merges cleanly" \
    '[ "$(outcome sync_new h_crisscross M)" = "a=LM1 b=Mf c=L d=LX e=U " ]'
  check "sync-base: the #24 recipe conflicts on criss-cross" '[ "$(outcome sync_24 h_crisscross M)" = conflict ]'
  check "sync-base: two landed heads merge cleanly" \
    '[ "$(outcome sync_new h_two_landed P M)" = "a=Pf b=Mf c=L d=0 e=0 " ]'
  check "sync-base: naming only the last landed head conflicts" '[ "$(outcome sync_new h_two_landed M)" = conflict ]'
  check "sync-base: the order the pairs are given in does not matter" \
    '[ "$(outcome sync_new h_two_landed M P)" = "a=Pf b=Mf c=L d=0 e=0 " ] \
      && [ "$(outcome sync_new h_synced_head M P)" = "a=LP b=Mf c=L d=0 e=0 " ]'
  check "sync-base: a resolution stands when a later landed head holds the earlier squash" \
    '[ "$(outcome sync_new h_synced_head P M)" = "a=LP b=Mf c=L d=0 e=0 " ]'
  check "sync-base: pre-merging a head that holds a landed squash keeps the resolution" \
    '[ "$(outcome sync_premerge h_synced_head P)" = "a=LP b=Mf c=L d=0 e=0 " ]'
  check "sync-base: a plain merge of that head conflicts" '[ "$(outcome merge_plain h_synced_head M)" = conflict ]'
  check "sync-base: main brings back an un-merged PR that landed" \
    '[ "$(outcome merge_plain h_unmerged main)" = "a=P b=0 c=L d=0 e=0 " ]'
  check "sync-base: listing an un-merged PR drops its change" \
    '[ "$(outcome sync_new h_unmerged P)" = "a=0 b=0 c=L d=0 e=0 " ]'
  check "sync-base: merging an un-merged head again brings nothing" \
    '[ "$(outcome merge_plain h_unmerged P)" = "a=0 b=0 c=L d=0 e=0 " ]'
  check "sync-base: reverting the un-merge first brings it back, and it stands once landed" \
    '[ "$(outcome merge_plain h_remerged P)" = "a=P b=0 c=L d=0 e=0 " ] \
      && [ "$(outcome sync_new h_remerged P)" = "a=P b=0 c=L d=0 e=0 " ]'
  outcome true h_synced_head_clash >/dev/null
  check "sync-base: a new conflict there stops, naming only its file" \
    '[ "$(cd "$REPOS/synced-head" && sync_new P M | sed -n "s/^[0-9]* [0-9a-f]* [123]$(printf "\t")//p" | sort -u)" = c ]'
  check "sync-base: a squash the base lacks is left out" \
    '[ "$(outcome sync_behind h_synced_head P M)" = "a=LP b=Me c=L d=0 e=0 " ]'
  check "sync-base: an unknown head is an error, not a conflict" '[ "$(outcome sync_new h_single deadbeef)" = "error 2" ]'
  check "sync-base: a signing failure is an error, not a conflict" '[ "$(outcome sync_unsignable h_single M)" = "error 2" ]'
  outcome sync_new h_single M >/dev/null
  check "sync-base: one commit on the lane, parents lane and main" \
    '[ "$(git -C "$REPOS/single" log -1 --format=%P lane)" = "$(git -C "$REPOS/single" rev-parse lane@{1} main | xargs)" ]'
else
  echo "skip sync-base: pickup-task is not installed"
fi

# Each history leaves #N's branch N checked out at its head, with tag held on the head a lane holds.
h_n() { new_repo sync-only; branch N; put a=N; g tag held; }
h_syncs() { h_n; on main; put b=X; on N; merge main; on main; put c=Y; on N; merge main; }
h_fix() { h_syncs; put d=F; }
h_premerge() { h_n; branch P main; put e=P; on N; merge P; }
h_unmerge() { h_premerge; g tag -f held; g revert --no-edit -m 1 HEAD; }
h_resolved() { h_n; on main; put a=X; on N; g merge -q main; put a=NX; }
h_fold() { h_n; branch M main; put b=Me; on N; merge M; g tag -f held; land M b=Me; on N
  (cd "$repo" && sync_new M); }
h_fold_moved() { h_n; branch M main; put b=Me; on N; merge M; g tag -f held; on M; put b=Mf
  on main; put b=Mf; on N; g merge -q main; put b=Mf; }
h_fold_resolved() { h_n; branch M main; put a=Me; on N; g merge -q M; put a=NMe; g tag -f held
  land M a=Me; on N; (cd "$repo" && sync_new M); }
h_fold_synced() { h_synced_head; g tag held; (cd "$repo" && sync_new P M); g branch -m lane N; }
h_octopus() { h_n; branch X main; put b=X; branch Y main; put c=Y; on main; merge X; merge Y; on N
  g merge -q --no-edit X Y; }
h_stacked() { new_repo sync-only; branch B; put d=B; branch N; put a=N; g tag held; on B; put e=B; on N; merge B; }
h_missing() { h_syncs; rm -f "$repo/.git/objects/$(g rev-parse main~ | sed 's|^..|&/|')"; }
h_elsewhere() { h_n; on main; branch other; put d=O; g tag -f held; on main; put b=X; on N; merge main; }

if [ -n "$pickup_task" ]; then
  sync_only_says() (
    export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
    rm -rf "$REPOS"
    "$1" >/dev/null 2>&1
    cd "$repo"
    bash "$pickup_task/sync-only.sh" "${2:-held}" N "${3:-main}" 2>/dev/null
    echo $?
  )
  sync_only() { sync_only_says "$@" | tail -1; }
  check "sync-only: merges of main pass" '[ "$(sync_only h_syncs)" = 0 ]'
  check "sync-only: no move passes" '[ "$(sync_only h_n)" = 0 ]'
  check "sync-only: a fix after the syncs fails" '[ "$(sync_only h_fix)" = 1 ]'
  check "sync-only: a pre-merge of a head main lacks fails" '[ "$(sync_only h_premerge)" = 1 ]'
  check "sync-only: an unmerge revert fails" '[ "$(sync_only h_unmerge)" = 1 ]'
  check "sync-only: a hand-resolved conflict with main fails" '[ "$(sync_only h_resolved)" = 1 ]'
  check "sync-only: a fold over a conflict-free pre-merge passes" '[ "$(sync_only h_fold)" = 0 ]'
  check "sync-only: a fold over a hand-resolved pre-merge fails" '[ "$(sync_only h_fold_resolved)" = 1 ]'
  check "sync-only: a fold of a landed head holding an earlier squash fails" \
    '[ "$(sync_only h_fold_synced)" = 1 ] && [ "$(git -C "$REPOS/synced-head" log -1 --format=%P N)" = "$(git -C "$REPOS/synced-head" rev-parse held main | xargs)" ]'
  check "sync-only: a fold a plain merge cannot reproduce fails" '[ "$(sync_only h_fold_moved)" = 1 ]'
  check "sync-only: the fix is the commit it names" \
    '[ "$(sync_only_says h_fix)" = "$(git -C "$REPOS/sync-only" rev-parse N) is not a two-parent merge
1" ]'
  check "sync-only: an octopus merge fails" '[ "$(sync_only h_octopus)" = 1 ]'
  check "sync-only: merges of a stack member's base pass against that base" '[ "$(sync_only h_stacked held B)" = 0 ]'
  check "sync-only: merges of a stack member's base fail against main" '[ "$(sync_only h_stacked)" = 1 ]'
  check "sync-only: a held head the branch lacks fails" '[ "$(sync_only h_elsewhere)" = 1 ]'
  check "sync-only: a missing object is an error, not a move" '[ "$(sync_only h_missing)" = 2 ]'
  check "sync-only: an unknown held head is an error" '[ "$(sync_only h_syncs deadbeef)" = 2 ]'
else
  echo "skip sync-only: pickup-task is not installed"
fi

# Every history's check is a cap of 7 lines on each file; lane is the PR, main the default branch, A an approved PR ahead.
lines() { seq "$1" "$2"; }
h_trial() {
  new_repo trial; put a="$(lines 1 5)"
  branch lane; put a="$1$(lines 1 5)"
  branch A main; put a="$(lines 1 5)$2"; on lane
}
h_trial_over() { h_trial $'x\ny\n' $'\nz'; }
h_trial_fits() { h_trial $'x\n' $'\nz'; }
h_trial_main() { h_trial_over; on main; merge A; g branch -qf A main; on lane; }
h_trial_conflict() { h_trial_over; on A; put a="$(lines 11 19)" b="$1"; on lane; }
h_trial_conflict_fits() { h_trial_conflict 1; }
h_trial_conflict_over() { h_trial_conflict "$(lines 1 8)"; }
h_trial_hook() { h_trial_conflict_fits; printf '#!/bin/sh\ntouch "%s/hook-ran"\n' "$repo" > "$repo/.git/hooks/post-checkout"; chmod +x "$repo/.git/hooks/post-checkout"; }
h_trial_quoted() { h_trial_fits; on A; put 'q"q=1'; on lane; put 'q"q=2'; }
h_trial_folder() { h_trial_fits; on A; mkdir "$repo/p"; put p/q=1; on lane; put p=1; }
h_trial_landed() {
  h_trial_over; on A; put a="$(lines 11 15)"; on lane; g merge -q A; put a="$(lines 1 6)"
  land A a="$(lines 11 15)"; on lane
}
h_trial_not_ours() { h_trial_fits; on A; put b="$(lines 1 8)"; on lane; }
h_trial_gone() { h_trial_fits; on A; put "b [é]=$(lines 1 8)"; on main; put "b [é]=m"; on lane; }

if [ -n "$pickup_task" ]; then
  # trial <history> [<check>] — what the trial prints, its exit, and "changed" when it left anything behind.
  trial() (
    export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
    rm -rf "$REPOS"
    "$1" >/dev/null 2>&1
    left() { git worktree list; git for-each-ref; git status --porcelain --ignored; find . -path ./.git -prune -o -type f -exec cksum {} +; }
    cd "$repo" && before=$(left)
    cap='for f in *; do [ "$(wc -l < "$f")" -le 7 ] || { echo "over: $f"; r=1; }; done; exit ${r:-0}'
    bash "$pickup_task/trial-merge.sh" ${TRIAL_REFS:-lane main A} -- bash -c "${2:-$cap}" 2>/dev/null
    echo "exit $?"
    [ "$(left)" = "$before" ] || echo changed
  )
  check "trial-merge: two branches that fit alone and not together fail" '[ "$(trial h_trial_over)" = "over: a
exit 1" ]'
  check "trial-merge: each of them passes alone" \
    '[ "$(cd "$REPOS/trial" && for r in lane A; do git show "$r:a" | wc -l; done | xargs)" = "7 6" ]'
  check "trial-merge: two that fit together pass" '[ "$(trial h_trial_fits)" = "exit 0" ]'
  check "trial-merge: the default branch counts too" '[ "$(trial h_trial_main)" = "over: a
exit 1" ]'
  check "trial-merge: a conflicting file is named and left out" '[ "$(trial h_trial_conflict_fits)" = "not checked: a
exit 0" ]'
  check "trial-merge: the files beside it are still checked" '[ "$(trial h_trial_conflict_over)" = "not checked: a
over: b
fails without lane too
exit 3" ]'
  check "trial-merge: a conflicting file the PR lacks is left out" '[ "$(trial h_trial_gone)" = "not checked: b [é]
exit 0" ]'
  check "trial-merge: a check that cannot start is an error, not a failure" '[ "$(trial h_trial_fits "exit 127")" = "exit 2" ]'
  check "trial-merge: no project hook runs" '[ "$(trial h_trial_hook)" = "not checked: a
exit 0" ]'
  check "trial-merge: a conflict on a name git quotes is an error" '[ "$(trial h_trial_quoted)" = "exit 2" ]'
  check "trial-merge: a file against a folder is an error" '[ "$(trial h_trial_folder)" = "exit 2" ]'
  check "trial-merge: a conflict the PR resolved before the other landed is checked" \
    '[ "$(TRIAL_REFS="lane A:A-squash main" trial h_trial_landed)" = "exit 0" ]'
  check "trial-merge: without the landed pair it is left out" '[ "$(TRIAL_REFS="lane main" trial h_trial_landed)" = "not checked: a
exit 0" ]'
  check "trial-merge: a failure the PR did not cause is told apart" '[ "$(trial h_trial_not_ours)" = "over: b
fails without lane too
exit 3" ]'
  check "trial-merge: an unknown head is an error" \
    '(cd "$REPOS/trial" && bash "$pickup_task/trial-merge.sh" deadbeef main -- true 2>/dev/null); [ $? -eq 2 ]'
else
  echo "skip trial-merge: pickup-task is not installed"
fi

pr_cleanup="$(bundle_scripts pr-cleanup)"
if [ -n "$pr_cleanup" ]; then
  WS="$STATE/watch"
  mkdir -p "$WS/bin" "$WS/d"
  cat > "$WS/bin/gh" <<'EOF'
#!/usr/bin/env bash
d=$GH_STUB
echo "$1 $2" >> "$d/calls"
pr=$3
for a; do case $a in n=*) pr=${a#n=} ;; esac; done
[ ! -f "$d/$pr.down.$1.$2" ] || exit 1
case "$1 $2 $*" in
  "pr view "*)
    IFS='|' read -r st merged auto head < "$d/$pr"
    awk 'NF {print $1, $2}' "$d/$pr.checks" | jq -Rn --arg st "$st" --arg m "$merged" --arg a "$auto" --arg h "$head" '
      {pass: "SUCCESS", fail: "FAILURE", cancel: "CANCELLED"} as $c
      | {state: $st, mergedAt: (if $m == "" then null else $m end), headRefOid: $h,
         autoMergeRequest: (if $a == "true" then {} else null end),
         statusCheckRollup: [inputs | split(" ") | {__typename: "CheckRun", name: .[0],
           status: (if .[1] == "pending" then "IN_PROGRESS" else "COMPLETED" end), conclusion: $c[.[1]]}]}' ;;
  "api graphql "*"stack {"*)
    q='' prev=''
    for a; do [ "$prev" != -q ] || q=$a; prev=$a; done
    jq -r "$q" "$d/stack.json" ;;
  "api graphql "*) cat "$d/$pr.threads" 2>/dev/null || true ;;
  "api repos/"*) [ ! -f "$d/rules.down" ] || exit 1; printf 'Tests\nLint\n' ;;
esac
EOF
  chmod +x "$WS/bin/gh"
  # member <pr> <state|mergedAt|auto|head> <check bucket>...
  member() { echo "$2" > "$WS/d/$1"; printf '%s\n' "${@:3}" > "$WS/d/$1.checks"; rm -f "$WS/d/$1".threads "$WS/d/$1".down.*; }
  watch() { PATH="$WS/bin:$PATH" GH_STUB="$WS/d" PR_WATCH_INTERVAL=0 PR_WATCH_PASSES=2 \
    bash "$pr_cleanup/watch.sh" main "$@" 2>/dev/null; echo "exit $?"; }
  green=("Tests pass" "Lint pass")

  member 1 "OPEN||true|a1" "${green[@]}"
  check "watch: an armed, green PR waits for the merge" '[ "$(watch 1)" = "exit 3" ]'
  member 1 "MERGED|T|true|a1" "${green[@]}"
  check "watch: a merged PR ends it" '[ "$(watch 1)" = "PR 1 MERGED at T
exit 0" ]'
  member 1 "OPEN||false|a1" "${green[@]}"
  check "watch: an unarmed PR ends it" '[[ "$(watch 1)" == "PR 1 auto-merge NOT ARMED"* ]]'
  member 1 "OPEN||true|a1" "Tests cancel" "Lint pass"
  check "watch: a cancelled check ends it" '[[ "$(watch 1)" == "PR 1 CHECKS FAILED/CANCELLED: Tests"* ]]'
  member 1 "OPEN||true|a1" "Tests pass"
  check "watch: a required check never reported ends it" '[[ "$(watch 1)" == "PR 1 BLOCKED: required check never reported: Lint "* ]]'
  member 1 "OPEN||true|a1" "${green[@]}"; echo "t1 bot a.ts url" > "$WS/d/1.threads"
  check "watch: an open thread ends it" '[[ "$(watch 1)" == "PR 1 UNRESOLVED REVIEW THREADS:"* ]]'

  member 1 "OPEN||false|a1" "${green[@]}"; member 2 "OPEN||false|b1" "${green[@]}"
  check "watch: a green pinned stack prints STACK GREEN" '[ "$(watch 1=a1 2=b1)" = "STACK GREEN
exit 0" ]'
  check "watch: a moved head ends it" '[[ "$(watch 1=a1 2=b0)" == "PR 2 HEAD MOVED: b1, pinned b0"* ]]'
  member 2 "OPEN||false|b1" "Tests pending" "Lint pass"
  check "watch: a pending member keeps the stack waiting" '[ "$(watch 1=a1 2=b1)" = "exit 3" ]'
  member 1 "OPEN||false|a1" "Tests fail" "Lint pass"; member 2 "OPEN||false|b1" "Tests pass"
  check "watch: every member that ends a stack is reported" '[ "$(watch 1=a1 2=b1)" = "PR 1 CHECKS FAILED/CANCELLED: Tests
PR 2 BLOCKED: required check never reported: Lint 
exit 0" ]'
  member 1 "OPEN||false|a1" "${green[@]}"; member 2 "OPEN||false|b1" "${green[@]}"; touch "$WS/d/2.down.api.graphql"
  check "watch: a failed thread read is unknown, never clean" '[ "$(watch 1=a1 2=b1)" = "exit 3" ]'
  touch "$WS/d/1.down.pr.view"; rm "$WS/d/2.down.api.graphql"
  check "watch: a failed PR read is unknown, never clean" '[ "$(watch 1=a1 2=b1)" = "exit 3" ]'
  member 1 "OPEN||false|a1" "${green[@]}"; member 2 "OPEN||false|b1" "${green[@]}"; rm -f "$WS/d/calls"
  watch 1=a1 2=b1 >/dev/null
  check "watch: one rules read, then two calls per member per pass" '[ "$(wc -l < "$WS/d/calls" | tr -d " ")" = 5 ]'
  member 1 "OPEN||true|a1" "${green[@]}"; rm -f "$WS/d/calls"
  check "watch: a pass that would overrun the time budget ends it" '[ "$(PR_WATCH_PASSES=2 PR_WATCH_INTERVAL=5 PR_WATCH_SECONDS=5 \
    PATH="$WS/bin:$PATH" GH_STUB="$WS/d" bash "$pr_cleanup/watch.sh" main 1 2>/dev/null; echo "exit $?")" = "exit 3" ] \
    && [ "$(wc -l < "$WS/d/calls" | tr -d " ")" = 3 ]'
  limited() { PR_WATCH_SINCE=$1 PR_WATCH_LIMIT=60 watch "${@:2}"; }
  member 1 "OPEN||true|a1" "Tests pending" "Lint pass"
  check "watch: a check pending past the limit ends it" '[ "$(limited 0 1)" = "PENDING PAST 60s
exit 0" ]'
  check "watch: a check pending within the limit waits" '[ "$(limited "$(date +%s)" 1)" = "exit 3" ]'
  touch "$WS/d/rules.down"
  check "watch: branch rules unreadable past the limit end it" '[ "$(limited 0 1)" = "RULES UNREADABLE for 60s
exit 0" ]'
  rm "$WS/d/rules.down"
  check "watch: two unpinned PRs are a usage error" '[ "$(watch 1 2)" = "exit 2" ]'
  check "watch: a stack pins every member" '[ "$(watch 1=a1 2)" = "exit 2" ]'

  # stack <N>:<state>:<head>... — the stack's entries, bottom first
  stack() { printf '%s\n' "$@" | jq -Rn '{data: {repository: {pullRequest: {stack: {entries: {nodes:
    [inputs | split(":") | {pullRequest: {number: (.[0] | tonumber), state: .[1], headRefOid: .[2]}}]}}}}}}' \
    > "$WS/d/stack.json"; }
  pins() { PATH="$WS/bin:$PATH" GH_STUB="$WS/d" bash "$pr_cleanup/stack-pins.sh" "$@" 2>/dev/null; echo "exit $?"; }
  rm -f "$WS/d/"*.down.*
  stack 1:MERGED:a1 2:OPEN:b1 3:OPEN:c1
  check "stack-pins: the open members at their pins match" '[ "$(pins 2=b1 3=c1)" = "exit 0" ]'
  check "stack-pins: a moved head is a difference" '[ "$(pins 2=b0 3=c1)" = "pinned only: 2=b0
stack only: 2=b1
exit 1" ]'
  check "stack-pins: an open member above the top is a difference" '[ "$(pins 2=b1)" = "stack only: 3=c1
exit 1" ]'
  check "stack-pins: an unpinned member below is a difference" '[ "$(pins 3=c1)" = "stack only: 2=b1
exit 1" ]'
  echo '{"data": {"repository": {"pullRequest": {"stack": null}}}}' > "$WS/d/stack.json"
  check "stack-pins: a PR in no stack is a difference" '[[ "$(pins 3=c1)" == "#3 is in no stack"*"exit 1" ]]'
  touch "$WS/d/3.down.api.graphql"
  check "stack-pins: an unreadable stack is an error, not a match" '[ "$(pins 3=c1)" = "exit 2" ]'
else
  echo "skip watch: pr-cleanup is not installed"
fi

pickup_epic="$(bundle_scripts pickup-epic)"
if [ -n "$pickup_epic" ]; then
  US="$STATE/usage"; mkdir -p "$US"; later=$(( $(date +%s) + 3600 )); past=$(( $(date +%s) - 60 ))
  # snap <5h %> <5h reset> <7d %> <7d reset>
  snap() { jq -n --argjson h "$1" --argjson hr "$2" --argjson d "$3" --argjson dr "$4" \
    '{rate_limits: {five_hour: {used_percentage: $h, resets_at: $hr}, seven_day: {used_percentage: $d, resets_at: $dr}}}' > "$US/u.json"; }
  usage() { bash "$pickup_epic/usage-check.sh" "$1" "${2:-$US/u.json}"; }
  snap 50 "$later" 50 "$later"
  check "usage: the normal band holds quietly" '[ -z "$(usage normal)" ]'
  check "usage: the high band reports a return to normal" '[ "$(usage high)" = NORMAL ]'
  snap 91 "$later" 50 "$later"
  check "usage: over 90 on 5h leaves the normal band" '[ "$(usage normal)" = HIGH ]'
  check "usage: the high band holds quietly" '[ -z "$(usage high)" ]'
  snap 50 "$later" 96 "$later"
  check "usage: over 95 on 7d leaves the normal band" '[ "$(usage normal)" = HIGH ]'
  snap 95 "$later" 50 "$later"
  check "usage: 95 on 5h hibernates, naming the limit and its reset" '[ "$(usage normal)" = "HIBERNATE 5h $later" ]'
  snap 95 "$later" 98 "$((later + 1))"
  check "usage: 98 on 7d hibernates on 7d, whatever 5h says" '[ "$(usage high)" = "HIBERNATE 7d $((later + 1))" ]'
  snap 99 "$past" 50 "$later"
  check "usage: a window already reset counts as empty" '[ -z "$(usage normal)" ]'
  check "usage: a missing snapshot is unwatched" '[[ "$(usage normal "$US/none.json")" == "UNWATCHED no snapshot"* ]]'
  echo '{"rate_limits": {"five_hour": {"used_percentage": 1}}}' > "$US/u.json"
  check "usage: a snapshot without figures is unwatched" '[[ "$(usage normal)" == "UNWATCHED no usage figures"* ]]'
  echo 'x' > "$US/u.json"
  check "usage: an unreadable snapshot is unwatched" '[[ "$(usage normal)" == "UNWATCHED unreadable"* ]]'
  check "usage: an unknown band is a usage error" '! usage low >/dev/null 2>&1'

  IA="$STATE/idle"; mkdir -p "$IA/projects/p"
  ago() { date -u -r $(( $(date +%s) - $1 )) +%Y-%m-%dT%H:%M:%S.123Z; }
  # entry <type> <seconds ago> [model]
  entry() { jq -cn --arg t "$1" --arg ts "$(ago "$2")" --arg m "${3:-claude-x}" \
    '{type: $t, timestamp: $ts, message: {model: $m}}'; }
  transcript() { printf '%s\n' "$@" > "$IA/projects/p/s.jsonl"; }
  idle_age() { CLAUDE_CONFIG_DIR="$IA" bash "$pickup_epic/idle-age.sh" "${1:-s}"; }
  near() { [ -n "$1" ] && [ "$1" -ge "$2" ] && [ "$1" -le $(( $2 + 5 )) ]; }
  transcript "$(entry assistant 600)" "$(entry system 10)"
  check "idle-age: a newer system line leaves the age at the last assistant entry" 'near "$(idle_age)" 600'
  transcript "$(entry assistant 900)" "$(entry assistant 300)" "$(entry user 100)"
  check "idle-age: the last assistant entry wins" 'near "$(idle_age)" 300'
  transcript "$(entry assistant 600)" "$(entry assistant 30 '<synthetic>')"
  check "idle-age: an entry Claude Code wrote itself is no model call" 'near "$(idle_age)" 600'
  transcript "$(entry user 60)"
  check "idle-age: no assistant entry prints nothing" '[ -z "$(idle_age)" ]'
  check "idle-age: no transcript prints nothing" '[ -z "$(idle_age none)" ]'

  # tree: a shell running a snapshot shell (with its own child) and a plain child, standing in for caffeinate
  bash -c 'sh -c "sleep 30; : /shell-snapshots/x" & sleep 30 & wait' & tree=$!
  sleep 30 & leaf=$!
  sleep 0.5
  check "descendants: finds every child and grandchild" '[ "$(bash "$pickup_epic/descendants.sh" "$tree" | wc -l)" -eq 3 ]'
  check "descendants: a process with no children prints nothing" '[ -z "$(bash "$pickup_epic/descendants.sh" "$leaf")" ]'
  shell=$(pgrep -P "$tree" -f /shell-snapshots/)
  check "new-shells: a snapshot shell not asked about is printed, the plain child is not" \
    '[ "$(bash "$pickup_epic/new-shells.sh" "$tree")" = "$shell" ]'
  check "new-shells: a shell already asked about prints nothing" '[ -z "$(bash "$pickup_epic/new-shells.sh" "$tree" "1,$shell")" ]'
  check "new-shells: a new shell beside an asked one prints every live shell" \
    '[ "$(bash "$pickup_epic/new-shells.sh" "$tree" 1)" = "$shell" ]'
  check "new-shells: a process with no shells prints nothing" '[ -z "$(bash "$pickup_epic/new-shells.sh" "$leaf")" ]'
  kill $(bash "$pickup_epic/descendants.sh" "$tree") "$tree" "$leaf" 2>/dev/null; wait 2>/dev/null

  UT="$STATE/unnamed.json"
  jq -n '[["k", null, "epic", "open"], ["k.1", "k", "task", "open"], ["k.10", "k", "task", "in_progress"],
    ["k.2", "k", "task", "closed"], ["k.3", "k", "epic", "open"], ["moved", "k.3", "task", "open"], ["k.4", "x", "task", "open"],
    ["k.5", "k", "task", "deferred"], ["t#1", "k", "task", "open"]]
    | map({id: .[0], parent: .[1], issue_type: .[2], status: .[3], title: "t"})' > "$UT"
  unnamed() { bash "$pickup_epic/unnamed-tickets.sh" "$UT" "${2:-k}" <<< "$1" | cut -f1 | paste -sd' ' -; }
  check "unnamed-tickets: open tickets at any depth, by parent, epics, closed and deferred left out" \
    '[ "$(unnamed "KAIZEN: none")" = "k.1 k.10 moved t#1" ]'
  check "unnamed-tickets: a longer ID does not name a shorter one" '[ "$(unnamed "KAIZEN: k.10, moved, t#1")" = "k.1" ]'
  check "unnamed-tickets: a ticket named on another line has not joined" '[ "$(unnamed "Dream filed k.1
- KAIZEN: k.10 moved t#1")" = "k.1" ]'
  check "unnamed-tickets: every ticket on the line passes" '[ -z "$(unnamed "KAIZEN: k.1, k.10, moved, t#1")" ]'
  check "unnamed-tickets: a run state with no KAIZEN line is printed, not passed" '[[ "$(unnamed "k.1 k.10")" == *"0 KAIZEN: lines"* ]]'
  check "unnamed-tickets: an unknown epic is printed, not passed" '[[ "$(unnamed "KAIZEN: k.1" none)" == "could not read"*"epic none is not in the export"* ]]'
  : > "$STATE/empty.json"
  check "unnamed-tickets: an empty export is printed, not passed" \
    '[[ "$(bash "$pickup_epic/unnamed-tickets.sh" "$STATE/empty.json" k <<< "KAIZEN: k.1")" == "could not read"* ]]'
  check "unnamed-tickets: an empty run state is printed, not passed" '[[ "$(unnamed "")" == "empty run state"* ]]'

  RS="$STATE/run-state.md"
  # state_check <text> — the check's output, then its exit code
  state_check() { printf '%s\n' "$1" > "$RS"; bash "$pickup_epic/run-state-check.sh" "$RS"; echo "exit $?"; }
  sample="## Kaizen
KAIZEN: k.1, k.10, moved, t#1

## Holds
- k.10: waits on #872
#872 opens a line with a PR number"
  check "run-state-check: a well-formed record passes" '[ "$(state_check "$sample")" = "exit 0" ]'
  check "run-state-check: the KAIZEN line under its heading still reads" '[ -z "$(unnamed "$sample")" ]'
  every=$(sed -n '/^## The run state/,/^## The coordinator field/s/^- `\(## [^`]*\)`.*/\1/p' "$pickup_epic/../SKILL.md")
  check "run-state-check: every heading SKILL.md lists passes, once each" \
    '[ "$(wc -l <<< "$every")" -ge 20 ] && [ "$(state_check "$every")" = "exit 0" ]'
  check "run-state-check: a repeated heading is refused, named" \
    '[ "$(state_check "$sample
## Holds")" = "repeated heading: ## Holds
exit 1" ]'
  check "run-state-check: an unknown heading is refused, named" \
    '[ "$(state_check "$sample
## Older text")" = "unknown heading: ## Older text
exit 1" ]'
  check "run-state-check: a fixed heading at another level is unknown" '[[ "$(state_check "### Holds")" == "unknown heading: ### Holds"*"exit 1" ]]'
  check "run-state-check: text above the first heading is refused" \
    '[[ "$(state_check "CURRENT, outranks everything below
$sample")" == "text before the first heading: CURRENT"*"exit 1" ]]'
  check "run-state-check: a second entry for one key under a heading is refused, named" \
    '[ "$(state_check "$sample
- k.10: held again")" = "repeated entry under ## Holds: k.10
exit 1" ]'
  check "run-state-check: one key under two headings passes, as do indented lines" \
    '[ "$(state_check "$sample
  note: a
  note: b
## Hibernated items
- k.10: resume")" = "exit 0" ]'
  marks=$(sed -n '/^- `## Run mark/,/^- `## Usage/p' "$pickup_epic/../SKILL.md" | grep -o '`[A-Z][A-Z ]*`' | tr -d '`')
  while read -r mark; do
    check "run-state-check: the listed run mark $mark passes" '[ "$(state_check "## Run mark
- $mark")" = "exit 0" ]'
  done <<< "$marks"
  check "run-state-check: a run mark SKILL.md does not list is refused, named" \
    '[ "$(state_check "## Run mark
- COORDINATION PAUSE")" = "unknown run mark: COORDINATION PAUSE
exit 1" ]'
  check "run-state-check: a second KAIZEN line is refused" \
    '[ "$(state_check "## Kaizen
KAIZEN: k.1
- KAIZEN: k.10")" = "repeated entry under ## Kaizen: KAIZEN
exit 1" ]'
  check "run-state-check: questions with a Checked: line pass" \
    '[ "$(state_check "## Questions
- A: which
  Checked: main at abc
- B: held back
  1. one
  - **Checked:** main at abc

## Holds
- k.1: no line needed")" = "exit 0" ]'
  check "run-state-check: each question with no Checked: line is refused, named" \
    '[ "$(state_check "## Questions
- A: which
  Checked: main at abc
- B: held back
- C: last")" = "no Checked: line on the question: B: held back
no Checked: line on the question: C: last
exit 1" ]'
  # sized <characters> — a record of exactly that many, the newline included, in two-byte characters
  sized() { printf '## Holds\n%s' "$(jq -nr --argjson n "$(($1 - 10))" '"é" * $n')"; }
  check "run-state-check: the size limit counts characters, not bytes" '[ "$(state_check "$(sized 16000)")" = "exit 0" ]'
  check "run-state-check: one character over is refused, with the size" \
    '[ "$(state_check "$(sized 16001)")" = "16001 characters, over the limit of 16000
exit 1" ]'
  : > "$RS"
  check "run-state-check: an empty file is refused, never written" '! bash "$pickup_epic/run-state-check.sh" "$RS" >/dev/null'
  check "run-state-check: a file of blank lines is refused" '[ "$(state_check "")" = "no heading in the run state
exit 1" ]'
  check "run-state-check: a missing file is refused" '! bash "$pickup_epic/run-state-check.sh" "$RS.none" >/dev/null'

  pickup_epics="$(bundle_scripts pickup-epics)"
  if [ -n "$pickup_epics" ]; then
    # epics_record <n> — the nth fenced block of pickup-epics' SKILL.md
    epics_record() { awk -v n="$1" '/^```/ {f++; next} f == 2 * n - 1' "${pickup_epics%/scripts}/SKILL.md"; }
    check "pickup-epics: the epic list passes the run-state check beside another record" \
      '[[ "$(epics_record 1)" == *"- epics: "* ]] && [ "$(state_check "$(epics_record 1)

$sample")" = "exit 0" ]'
    check "pickup-epics: a pointer passes the run-state check alone" \
      '[[ "$(epics_record 2)" == *"- run: "* ]] && [ "$(state_check "$(epics_record 2)")" = "exit 0" ]'
  else
    echo "skip pickup-epics: pickup-epics is not installed"
  fi
else
  echo "skip usage-check: pickup-epic is not installed"
fi

pr_review="$(bundle_scripts pr-review)"
if [ -n "$pr_review" ]; then
  SS="$STATE/stale"; mkdir -p "$SS"
  repo="$SS/repo"; git init -q -b main "$repo"
  g config user.name t && g config user.email t@t && g config commit.gpgsign false
  mkdir -p "$repo/lib/old" "$repo/lib/kept" "$repo/bin" "$repo/x"
  for f in lib/old/gone.ts lib/old/index.ts lib/kept/index.ts lib/old/moved.ts bin/run x/README.md; do echo "$f" > "$repo/$f"; done
  printf 'Uses `isCoherenceAnchorGrade`, `keptTerm`, `two words`, `s-id`, `kept/index.ts`,\n`gradeOf`, `--old-flag`, `call(x)[0]`, `live(`, `lib/kept` and `./kept/`.\n' > "$repo/README.md"
  g add -A && g commit -qm base; base=$(g rev-parse HEAD)
  g checkout -qb lane
  g rm -q lib/old/gone.ts lib/old/index.ts bin/run && g mv lib/old/moved.ts lib/kept/moved-to.ts
  echo 'keptTerm regradeOf gradeOfFit live(1)' > "$repo/a.ts"; echo gone > "$repo/README.md"; g add -A && g commit -qm head; head=$(g rev-parse HEAD)
  g checkout -q main; echo 'Uses `mainOnly`.' > "$repo/x/README.md"; g add -A && g commit -qm "main adds a name"
  # The three tickets as they read before 2026-12-29, when PR #896 of their repo had made them false.
  cat > "$SS/uadc_61" <<'EOF'
System coherence: HIP2-tier anchor ships a placement from a Gaia fit the tier pick refused
# What

System distance coherence ranks a HIP2-tier anchor on its HIP2 parallax, but
the record is often PLACED by a different fit: Bailer-Jones on a
non-anchor-grade Gaia parallax. The anchor pick and the placement then describe
two measurements, and the placement-consistency gate cannot catch it, because
`parallaxDistanceWithError` prefers any Gaia 5p fit and so agrees with the bad
placement.

# Evidence (measured 2026-09-24, V<=11 build)

- HIP 185 / HIP 190: HIP2 12.92 +/- 0.92 and 11.43 +/- 0.93 mas (77-87 pc).
  HIP 185's record ships B-J on Gaia 10.0796 +/- 0.1523 (RUWE 4.90, ipd 31),
  ~99 pc. Ranking the HIP2 tier on precision (7.1% vs 8.1%) moved the system
  87.5 -> 99.4 pc; stellata-uadc.40 therefore keeps precision out of the HIP2
  tier.
- HIP 81363 / 81332: HIP2 8.79 / 9.35 mas, Gaia 7.6467 (RUWE 4.46, ipd 53)
  places 81363 at 130.5 pc.

The letter tie-break only avoids this by luck; any system whose HIP2-tier
anchor is B-J-placed on a corrupted fit ships the corrupted placement to every
member.

# Candidate fixes (OPEN — not decided)

- Snap members onto the distance the anchor's tier evidence implies (1000 /
  HIP2 plx for the HIP2 tier) rather than the anchor record's distance.
- Or demote a HIP2-tier record from the anchor pick when its own distVia is
  bailer_jones / gaia_dr3_inversion on a fit isCoherenceAnchorGrade rejects.

# Acceptance

A HIP2-tier anchor never ships a placement from a fit the tier pick refused;
HIP 185 / 190 land within their HIP2 1-sigma; a test pins the case.

NOTES
Reparented 2026-09-29 from uadc to stellata-hooj: system distance coherence is a catalogue-build stage (scripts/catalog/multiplicity). The uadc.N id no longer names the parent.
Reparented 2026-11-11 to stellata-hooj.47 (stellata-hooj topical sub-epic). The ID prefix does not name the parent.
Reparented 2026-11-17 under its root-cause epic stellata-hooj.47.3 (was linked caused-by). The ID prefix does not name the parent.
EOF
  cat > "$SS/hooj_47_3" <<'EOF'
Mechanism: one fit-trust verdict per source, read by every stage that uses the fit
Mechanism for a recurring class: a Gaia (or Hipparcos) astrometric fit spoiled by an unresolved companion is trusted, because each pipeline stage applies its own trust test (gaia_5p_unreliable in Stage 3, the Stage 5 escape gates, Bailer-Jones eligibility in the distance cascade, isCoherenceAnchorGrade in system coherence), and the tests disagree.

# Instances (children of this epic; a bead with several causes stays where it is and links here caused-by)
stellata-hooj.29 (Stage 5 tier-4 gate trusts a fit Stage 3 calls unreliable), stellata-hhaw.45.17.13 (Stage 5 reads an orbit-perturbed Gaia proper motion Stage 3 routed to HIP2), stellata-uadc.61 (coherence anchor ships a placement from a fit the tier pick refused), stellata-rs2g (distance tier gated on RUWE, not parallax signal-to-noise).
Related: stellata-hooj.40 (the mirror case: HIP2's blended parallax trusted).

# Outcome
One fit-trust verdict per source and quantity (parallax, proper motion), decided once and read by Stage 3, the Stage 5 gates, the distance cascade and the coherence anchor pick. No stage keeps a private trust test.

# Acceptance
The per-stage tests are replaced by reads of the one verdict; a test pins the count of records where any consumer uses a fit the verdict refuses (toBe(0)). Rule: "One physical system shares one distance" under stellata-hooj.62.

NOTES
2026-12-23 instance from the review of PR #887 (stellata-hooj.68): HIP 57146's catalogue record binds a clean Gaia source (RUWE 1.00, 17.389 +/- 0.017 mas) but routes hip2_pm_discrepant, a companion sitting at 2.7 arcsec, and so takes HIP2's -320/+204 mas/yr from a fit with goodness_of_fit 99 where Gaia gives -180/+60. OWNER D1 (hooj.68) set the 5 arcsec gate; no gate tests HIP2's own fit quality. That verdict is this ticket's.
2026-12-26 instance from PR #884 (stellata-hooj.17.11.5.2): HIP 6694 now binds its own Gaia source 2587121486876087936 (13.980 +/- 0.099 mas, RUWE 3.04, companion Ab at 0.5 arcsec) and sits 2.7 pc from B (14.520 +/- 0.020 mas, RUWE 1.11), outside rule 4's 1.5 pc allowance: new row 01260+1315-AB wds.depth. A fit spoiled by its close companion, trusted for the distance.
EOF
  cat > "$SS/hooj_29" <<'EOF'
Stage 5 tier-4 escape gate trusts a Gaia fit Stage 3 calls unreliable (HD 151389 C rejected)
Stage 5's tier-4 escape-velocity gate (scripts/binaries/stage5_optical.py `_both_gaia_consistent`) reads each component's Gaia 5p proper motion from `_gaia_for_component` without consulting `gaia_5p_unreliable` (scripts/binaries/stage3_astrometry.py, RUWE > GAIA_RUWE_UNRELIABLE_THRESHOLD 1.4 or ipd_frac_multi_peak > 2%). A component that is itself an unresolved close pair carries orbital wobble in that PM, so the gate can reject a bound wide companion as optical.

# Case

WDS 16468+0821 AB,C (HD 151389 C, Gaia DR3 4445240440683286912, SID 309768). AB = Gaia 4445240440683287680, RUWE 13.03, itself WDS A 2784 AB at 0.3". Measured on main 5dec390b: projected 3120 AU at ~170 pc, no significant radial term (parallax gap 0.09 mas, under 3 sigma), v_transverse 3.14 km/s vs threshold 1.89 / 2.31 / 2.98 km/s at 1.0 / 1.5 / 2.5 Msun -> rejected. The orbital-PM budget does not rescue it: AB's parallax error (0.20 mas) keeps the pair from being positively collocated. The pair shipped until PR 221's multiples.tsv rebuild (MSC per-component masses); HD 151389 C now survives only as a standalone row, and SID 309768 is parked by stellata-hhaw.45.32.13.

# To do

1. Measure the population first: tier-4 rejections where either component fails gaia_5p_unreliable (count, and how many of those would keep with the unreliable PM excluded).
2. Decide the rule with the owner (skip the escape sub-gate, fall through to a lower tier, or substitute HIP2/system PM) - a verdict change across that population.

# Acceptance

The measured count is in this bead before any code; after the fix, 16468+0821 AB,C is a kept pair in multiples.tsv and HD 151389 C ships under SID 309768 with no SID event; a stage5_optical test pins an unreliable-fit component not driving a tier-4 rejection.

NOTES
Reparented 2026-11-11 to stellata-hooj.43 (stellata-hooj topical sub-epic). Owner freeze still holds: not before stellata-hhaw.45.17.6 lands. The ID prefix does not name the parent.
Reparented 2026-11-17 under its root-cause epic stellata-hooj.47.3 (was linked caused-by). The ID prefix does not name the parent.
EOF
  # stale_ticket <id> <description> [other fields json]
  stale_ticket() { jq -cn --arg i "$1" --arg d "$2" --argjson o "${3:-null}" '{id: $i, title: "t", description: $d,
    issue_type: "task", priority: 2, status: "open", created_at: "2025-01-01T00:00:00Z"} + $o'; }
  {
    stale_ticket stellata-uadc.61 "$(cat "$SS/uadc_61")"
    stale_ticket stellata-hooj.47.3 "$(cat "$SS/hooj_47_3")"
    stale_ticket stellata-hooj.29 "$(cat "$SS/hooj_29")"
    stale_ticket s-full "see lib/old/gone.ts:12"
    stale_ticket s-tail "see (old/gone.ts)."
    stale_ticket s-longer "see gone.tsx, begone.ts and gone.ts.snap"
    stale_ticket s-renamed "see moved.ts"
    stale_ticket s-shared "see index.ts and kept/index.ts"
    stale_ticket s-index "see old/index.ts"
    stale_ticket s-word "run it"
    stale_ticket s-run "bin/run"
    stale_ticket s-folder "all of lib/old, whatever"
    stale_ticket s-bin "in bin/."
    stale_ticket s-word-folder "the bin, lib/older, old/new.ts"
    stale_ticket s-live "lib/kept, kept/, keptTerm, two words, s-id, mainOnly"
    stale_ticket s-inside "see gradeOf."
    stale_ticket s-longer-name "gradeOfFit, live( and x--old-flags"
    stale_ticket s-flag "pass --old-flag"
    stale_ticket s-regex "call(x)[0]"
    stale_ticket s-design "nothing" '{"design": "isCoherenceAnchorGrade"}'
    stale_ticket s-accept "nothing" '{"acceptance_criteria": "isCoherenceAnchorGrade"}'
    stale_ticket s-closed "isCoherenceAnchorGrade" '{"status": "closed", "closed_at": "2025-02-01T00:00:00Z"}'
    stale_ticket s-id "a ticket named in the docs"
    stale_ticket s-wrapped "the star HIP
185, and J16468+0821AB"
    stale_ticket s-number "HIP 1850, HIP 185.5 and 116468+0821"
  } | jq -s . > "$SS/tickets.json"
  printf '16468+0821\n\nHIP 185\n' > "$SS/objects"
  stale() (cd "$repo/x" && python3 -I "$pr_review/stale_tickets.py" --tickets "$SS/tickets.json" "$@" 2>&1)
  stale_ids() { sed 1d <<< "$1" | cut -d' ' -f1 | sort | paste -sd' ' -; }
  out=$(stale main "$head")
  check "stale-tickets: the two tickets a deleted name made false are listed, with that name" \
    '[[ "$out" == *"stellata-uadc.61 P2 [name isCoherenceAnchorGrade]"* && "$out" == *"stellata-hooj.47.3 P2 [name isCoherenceAnchorGrade]"* ]]'
  check "stale-tickets: files and folders by path or unshared tail, names in any text field, whole and with any punctuation; closed tickets and live names left out" \
    '[ "$(stale_ids "$out")" = "s-accept s-bin s-design s-flag s-folder s-full s-index s-inside s-regex s-renamed s-run s-tail stellata-hooj.47.3 stellata-uadc.61" ]'
  check "stale-tickets: the counts lead, with a renamed file's old path and each emptied folder" \
    '[ "$(head -1 <<< "$out")" = "6 files and folders gone, 4 names retired, 0 objects given; open tickets citing one: 14" ]'
  g config color.ui always; g config diff.external true
  check "stale-tickets: the user's git diff settings change nothing" '[ "$(stale main "$head")" = "$out" ]'
  g config --unset color.ui; g config --unset diff.external
  check "stale-tickets: the diff starts at the fork, never at what the base gained since" '[[ "$out" != *mainOnly* ]]'
  check "stale-tickets: a diff that retires nothing says so in counts" \
    '[ "$(stale "$base" "$base")" = "0 files and folders gone, 0 names retired, 0 objects given; open tickets citing one: 0" ]'
  objects_out=$(stale --objects "$SS/objects" "$base" "$base")
  check "stale-tickets: an object ID is found across a line wrap and before a letter, never inside a longer number" \
    '[ "$(stale_ids "$objects_out")" = "s-wrapped stellata-hooj.29 stellata-uadc.61" ]'
  check "stale-tickets: the ticket citing a changed object is listed with it" \
    '[[ "$objects_out" == *"stellata-hooj.29 P2 [object 16468+0821]"* ]]'
  check "stale-tickets: a commit missing from the clone is an error, never an empty list" \
    '[[ "$(stale "$base" 0123456789abcdef0123456789abcdef01234567; echo "exit $?")" == *"not a commit in this clone"*"exit 1" ]]'
  [ -x /usr/bin/python3 ] && check "stale-tickets: the script compiles under the system Python" \
    '/usr/bin/python3 -c "import ast, sys; ast.parse(open(sys.argv[1]).read())" "$pr_review/stale_tickets.py"'
else
  echo "skip stale-tickets: pr-review is not installed"
fi

dream="$(bundle_scripts dream)"
if [ -n "$dream" ]; then
  DS="$STATE/dream"; mkdir -p "$DS/bin" "$DS/d"
  repo="$DS/repo"; git init -q -b main "$repo"
  g config user.name t && g config user.email t@t && g config commit.gpgsign false
  printf 'Uses `oldTerm`, `keptTerm` and `a.ts`.\n' > "$repo/README.md"; g add -A && g commit -qm base
  echo x > "$repo/a.ts"; g add -A && g commit -qm one; one=$(g rev-parse HEAD)
  printf 'Uses `keptTerm`.\n' > "$repo/README.md"; g add -A && g commit -qm two; two=$(g rev-parse HEAD)
  # pr <n> <mergedAt|""> <merge oid> <files...>
  pr() { jq -n --argjson n "$1" --arg m "$2" --arg o "$3" '$ARGS.positional as $f | {number: $n, title: "PR \($n)",
    body: "## Follow-ups\nfile hooj.9", additions: 1, deletions: 0, files: [$f[] | {path: .}],
    mergedAt: (if $m == "" then null else $m end), mergeCommit: (if $o == "" then null else {oid: $o} end)}' \
    --args "${@:4}" > "$DS/d/pr-$1.json"; }
  pr 1 2026-01-02T00:00:00Z "$one" a.ts README.md b.ts c.ts d.ts
  pr 2 2026-01-03T00:00:00Z "$two" README.md a.ts b.ts c.ts d.ts
  pr 3 2026-01-01T00:00:00Z "$one" a.ts README.md b.ts c.ts d.ts
  pr 4 "" "" a.ts
  pr 5 2026-01-04T00:00:00Z 0123456789abcdef0123456789abcdef01234567 a.ts
  jq -s '[.[] | {number, mergedAt}]' "$DS/d"/pr-[123].json > "$DS/d/list.json"
  cat > "$DS/bin/gh" <<'EOF'
#!/usr/bin/env bash
case "$1 $2" in
  "pr list") cat "$DREAM_STUB/${DREAM_LIST:-list.json}" ;;
  "pr view") [ "$4" = --repo ] && cat "$DREAM_STUB/${5/\//-}-$3.json" || cat "$DREAM_STUB/pr-$3.json" ;;
  "repo view") echo '{"nameWithOwner": "me/here"}' ;;
esac
EOF
  # ticket <id> <parent> <P> <created> <closed|""> <text> [notes] [deps json]
  ticket() { jq -cn --arg i "$1" --arg p "$2" --argjson P "$3" --arg c "$4" --arg x "$5" --arg t "$6" --arg n "${7:-}" \
    --argjson d "${8:-[]}" '{id: $i, parent: $p, priority: $P, issue_type: "task", created_at: $c, title: $t,
    status: (if $x == "" then "open" else "closed" end), closed_at: (if $x == "" then null else $x end),
    notes: $n, dependencies: $d}'; }
  w=2026-01-02T12:00:00Z
  {
    ticket t-ep.1 t-ep 2 "$w" "" "HIP 27989 drawn twice; see t-a3f8" "SAVED_QUESTION K: keep or drop HIP 27989
2026-01-02 OWNER K1, L2: keep HIP 27989
2025-06-01 OWNER Z9: an answer from before the window
UNRESOLVED (preflight): a gap found after the answers" \
      '[{"type": "caused-by", "depends_on_id": "t-mech"}]'
    ticket t-ep.2 t-ep 2 2025-01-01T00:00:00Z "" "HIP 27989 again, t-a3f8 and K1" "2026-01-03 CORRECTION: was false
UNRESOLVED (preflight): which way"
    ticket t-other.1 t-other 3 2025-01-01T00:00:00Z "" "HIP 27989 in another epic, cites \`oldTerm\`, t-a3f8 and K1"
    ticket t-mech t-other 3 2025-01-01T00:00:00Z "" "the mechanism"
    ticket t-a3f8 t-other 3 2025-01-01T00:00:00Z "" "a ticket cited by its ID"
    ticket t-ep.1.1 t-ep.1 3 "$w" "" "GJ 551 under a task"
    ticket t-ep.3 t-ep 3 2025-01-01T00:00:00Z "" "GJ 551 under the epic" "2026-01-02 SAVED_QUESTION A: unchecked, answered
2026-01-02 SAVED_QUESTION B: checked
Options: 1
Checked: main at abc
2026-01-02 OWNER A1: yes
2026-01-02 SAVED_QUESTION C: unchecked, withdrawn
2026-01-03 CORRECTION: SAVED_QUESTION C withdrawn: moot
2026-01-03 SAVED_QUESTION C: the letter reused
- **Checked:** main at abc
2025-06-01 SAVED_QUESTION D: unchecked, before the window
2026-03-01 SAVED_QUESTION E: after the window"
    ticket t-ep.4 t-ep 3 2026-01-03T00:30:00Z "" "filed as the last PR landed"
    ticket t-k.1 t-k 2 2025-01-01T00:00:00Z "" "an open kaizen item"
    ticket t-k.2 t-k 2 2025-01-01T00:00:00Z 2025-12-01T00:00:00Z "a closed kaizen item" "SAVED_QUESTION A: long settled"
    ticket t-k.3 t-k 2 2025-01-01T00:00:00Z "" "a kaizen item the record does not name" "2026-01-02 SAVED_QUESTION A: still open
Checked: main at abc
2026-01-02 OWNER SCOPE: unasked"
    for e in t-ep t-other; do jq -cn --arg e "$e" '{id: $e, parent: "", priority: 2, issue_type: "epic",
      created_at: "2025-01-01T00:00:00Z", status: "open", title: $e}'; done
    jq -cn '{id: "t-k", parent: "", priority: 3, issue_type: "epic", created_at: "2025-01-01T00:00:00Z",
      status: "open", title: "kaizen", metadata: {dream_record: "DREAM 1 2: approved A → t-k.1; rejected B X; kaizen t-k.1 checked 0, t-k.2 checked 1"}}'
  } | jq -s . > "$DS/d/tickets.json"
  chmod +x "$DS/bin/gh"
  digest() (cd "$repo" && PATH="$DS/bin:$PATH" DREAM_STUB="$DS/d" \
    python3 -I "$dream/digest.py" --tickets "${tickets:-$DS/d/tickets.json}" "$@" 2>&1)
  in_section() { awk -v h="## $1" 'index($0, h) == 1 {on = 1; next} /^## / {on = 0} on' <<< "$2"; }

  out=$(digest --kaizen t-k last 2)
  check "dream: last N takes the latest merges, in merge order" '[[ "$out" == *"2 PRs #1..#2"* ]]'
  check "dream: a range takes the merged PRs inside it" '[[ "$(digest 2..3)" == *"2 PRs #3..#2"* ]]'
  check "dream: an unmerged PR is refused" '[[ "$(digest 1 4)" == *"not merged: #4"* ]]'
  check "dream: no window is a usage error" '[[ "$(digest)" == usage:* ]]'
  check "dream: last 0 is a usage error" '[[ "$(digest last 0)" == usage:* ]]'
  jq -n '[range(100) | {number: (. + 10), mergedAt: "2026-01-02T00:00:00Z", updatedAt: "2026-02-01T00:00:00Z"}]' \
    > "$DS/d/full-recent.json"
  jq -n '[range(1000) | {number: (. + 500)}]' > "$DS/d/full-range.json"
  check "dream: last N refuses a full list that may miss an earlier merge" \
    '[[ "$(DREAM_LIST=full-recent.json digest last 2)" == *"stopped before the window"* ]]'
  check "dream: a range refuses a full list that starts above it" \
    '[[ "$(DREAM_LIST=full-range.json digest 1..600)" == *"stopped before the window"* ]]'
  check "dream: tied hot files are listed by path" \
    '[ "$(in_section "Hot files" "$(digest 1..3)" | tr "\n" " " | xargs)" = "3 README.md 3 a.ts 3 b.ts 3 c.ts 3 d.ts" ]'
  ids=$(in_section "Recurring identifiers" "$out")
  check "dream: an identifier in 3 tickets under 2 epics recurs" '[[ "$ids" == "HIP 27989 (3 tickets, 2 epics)"* ]]'
  check "dream: two tasks under one epic are one epic" '[[ "$ids" != *"GJ 551"* ]]'
  check "dream: ticket IDs and answer letters are no identifiers" '[[ "$ids" != *a3f8* && "$ids" != *K1* ]]'
  decisions=$(in_section "Decision notes" "$out")
  check "dream: decision notes come from the window only" \
    '[[ "$decisions" == *"OWNER K1, L2: keep"* && "$decisions" != *"OWNER Z9"* ]]'
  check "dream: answers count by letter; a question an OWNER note follows is not open, one after the last is" \
    '[[ "$decisions" == *"t-ep.1 answers 2 corrections 0 questions 1"* ]]'
  check "dream: scope the owner adds settles no open question" \
    '[[ "$decisions" == *"t-k.3 answers 1 corrections 0 questions 1"* ]]'
  check "dream: a correction is a decision note" '[[ "$decisions" == *"t-ep.2: CORRECTION"* ]]'
  check "dream: an undated open question counts on a live ticket, not on one closed before the window" \
    '[[ "$decisions" == *"t-ep.2 answers 0 corrections 1 questions 1"* && "$decisions" != *"long settled"* ]]'
  check "dream: a question is open until its own letter is answered or withdrawn" '[[ "$decisions" == *"t-ep.3 answers 1 corrections 1 questions 3"* ]]'
  check "dream: saved questions with no Checked: line are listed, answered or not; undated ones on a live ticket too" \
    '[[ "$(in_section "Saved questions with" "$out")" == "t-ep.1: (undated) SAVED_QUESTION K: keep or drop HIP 27989"$'"'\\n'"'"t-ep.3: SAVED_QUESTION A: unchecked, answered"$'"'\\n'"'"t-ep.3: SAVED_QUESTION C: unchecked, withdrawn" ]]'
  check "dream: a ticket filed as the last PR lands is in the window" \
    '[[ "$(in_section "Tickets created" "$out")" == *"t-ep.4 "* ]]'
  check "dream: an instance outranking its mechanism is an inversion" '[[ "$out" == *"t-ep.1 P2 -> mechanism t-mech P3"* ]]'
  retired_head=$(grep "^## Retired" <<< "$out")
  check "dream: a term gone from the tree is retired, one still in it, or naming a file there, is not" \
    '[[ "$retired_head" == *oldTerm* && "$retired_head" != *keptTerm* && "$retired_head" != *a.ts* ]]'
  check "dream: an open ticket citing a retired term is listed" \
    '[[ "$(in_section "Retired vocabulary" "$out")" == *"t-other.1 P3 [oldTerm]"* ]]'
  check "dream: merge commits missing from the clone skip retired vocabulary, never report none" \
    '[[ "$(digest 5)" == *"Retired vocabulary"*"skipped, the merge commits are not in this clone"* ]]'
  record=$(in_section "Previous dream" "$out")
  check "dream: the previous record is read" '[[ "$record" == *"DREAM 1 2: approved A"* ]]'
  check "dream: the tickets the record names are read, open or closed, and no others" \
    '[[ "$record" == *"t-k.1 | open"* && "$record" == *"t-k.2 | closed"* && "$record" != *t-k.3* ]]'
  jq 'map(if .id == "t-k" then .metadata.dream_record |= sub("^DREAM 1 2:"; "DREAM 1 2 (in progress):") else . end)' \
    "$DS/d/tickets.json" > "$DS/d/inprogress.json"
  check "dream: a finished record says so, one in progress says the run was interrupted" \
    '[[ "$record" != *"IN PROGRESS"* && "$(tickets="$DS/d/inprogress.json" digest --kaizen t-k last 2)" == *"IN PROGRESS: that run was interrupted"* ]]'
  check "dream: a run with no kaizen epic says so" '[[ "$(digest last 2)" == *"no kaizen epic given"* ]]'
  [ -x /usr/bin/python3 ] && check "dream: the digest compiles under the system Python ($(/usr/bin/python3 --version 2>&1))" \
    '/usr/bin/python3 -c "import ast, sys; ast.parse(open(sys.argv[1]).read())" "$dream/digest.py"'
  jq 'map(if .id == "t-mech" then del(.created_at) else . end)' "$DS/d/tickets.json" > "$DS/d/short.json"
  check "dream: an export ticket missing a required field is refused, naming both" \
    '[[ "$(tickets="$DS/d/short.json" digest 1 2)" == *"t-mech lacks created_at"* ]]'
  check "dream: --help lists the export fields" '[[ "$(python3 -I "$dream/digest.py" --help)" == *"Required fields: id,"* ]]'
  check "dream: an unknown kaizen epic is refused" '[[ "$(digest --kaizen t-none last 2)" == *"t-none not found"* ]]'

  # other_pr <owner-repo> <n> <files...>: a PR of another repo, merged after every one of this repo's
  other_pr() { pr "$2" 2026-01-05T00:00:00Z 0123456789abcdef0123456789abcdef01234567 "${@:3}"
    mv "$DS/d/pr-$2.json" "$DS/d/$1-$2.json"; }
  other_pr me-tools 62 README.md; other_pr me-tools 63 README.md; other_pr me-tools 64 README.md
  other_pr them-lib 7 README.md
  mixed=$(digest 1 '#2' tools#62 me/tools#63 tools#64 them/lib#7)
  check "dream: a list mixes this repo's PRs with other repos', each printed with its repo" \
    '[ "$(in_section "PRs (merge" "$mixed" | cut -d" " -f1 | xargs)" = "#1 #2 tools#62 tools#63 tools#64 them/lib#7" ]'
  check "dream: the window runs to another repo's last merge" \
    '[[ "$mixed" == *"6 PRs #1..them/lib#7, window 2026-01-02 00:00 .. 2026-01-05 00:00"* ]]'
  check "dream: one path in two repos is two hot files" \
    '[ "$(in_section "Hot files" "$mixed" | xargs)" = "3 tools:README.md" ]'
  check "dream: follow-ups name the other repo" '[[ "$(in_section "PR follow-ups" "$mixed")" == *"tools#62: file hooj.9"* ]]'
  check "dream: retired vocabulary reads this repo's PRs in a mixed window, and says so" \
    '[[ "$(grep "^## Retired" <<< "$mixed")" == *"the current repo'"'"'s PRs only"*oldTerm* ]]'
  check "dream: a window with none of this repo's PRs skips retired vocabulary" \
    '[[ "$(digest tools#62)" == *"Retired vocabulary"*"skipped, the window has none"* ]]'
  check "dream: this repo named in full is this repo, and a PR named twice is listed once" \
    '[[ "$(digest 1 here#1 Me/Here#2)" == *"2 PRs #1..#2"*oldTerm* ]]'
  check "dream: another repo is one repo in any letter case" \
    '[[ "$(digest tools#62 Tools#62 ME/tools#62)" == *"1 PRs tools#62..tools#62"* \
      && "$(in_section "Hot files" "$(digest tools#62 Tools#63 tools#64)" | xargs)" = "3 tools:README.md" ]]'
  printf '#!/bin/sh\necho "no such repository" >&2; exit 1\n' > "$DS/gh-fails"; chmod +x "$DS/gh-fails"
  mkdir -p "$DS/failbin" && mv "$DS/gh-fails" "$DS/failbin/gh"
  check "dream: a gh failure prints gh's own reason, no traceback" \
    '[ "$(cd "$repo" && PATH="$DS/failbin:$PATH" python3 -I "$dream/digest.py" --tickets "$DS/d/tickets.json" 1 2>&1)" = "gh pr view failed: no such repository" ]'
  for bad in tools# tools62 '#' /tools#62 a/b/c#62 tools#62x tools#62..64; do
    check "dream: $bad in a list is a usage error" '[[ "$(digest 1 "$bad")" == usage:* ]]'
  done
else
  echo "skip dream: dream is not installed"
fi

[ "$failures" -eq 0 ] && echo "all passed" || { echo "$failures failed"; exit 1; }
