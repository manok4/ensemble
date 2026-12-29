#!/usr/bin/env bash
# EN56 U6. A PR repair that changes app code runs the checks it can reach, once,
# before it is pushed. A repair to documents or tests alone runs nothing.
#
# The checks take a file, so the controls below run them on a broken copy.
set -u
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
. "$ROOT/tests/lib/assert.sh"
TEST_NAME="en-resolve-pr verifies its repair"
SK="$ROOT/skills/en-resolve-pr/SKILL.md"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT

in_order() { # <SKILL.md> : record, verify, freeze, push check, in step 9
  local last=0 line text
  for text in '`CHECK record` with `{"reason": "<what the repair changed>", "affected": ["C1"]}`' '`/en-qa --verify` with the same base and plan, once' \
              '`CHECK verify --freeze`' '`CHECK verify --push` must pass right before the push' '**Reply and resolve**'; do
    line=$(grep -nF -- "$text" "$1" | head -1 | cut -d: -f1)
    [ -n "$line" ] && [ "$line" -gt "$last" ] || return 1
    last=$line
  done
}
inert_free() { grep -qF '**A repair to documents or tests alone runs nothing**' "$1"; }

in_order "$SK";   assert_exit_code 0 $? "record affected, verify, freeze, check, push, reply"
inert_free "$SK"; assert_exit_code 0 $? "a repair to inert paths runs nothing"
body=$(cat "$SK")
for clause in 'or `"all"` when unsure' 'without pushing or resolving' 'commit it by path on its own, before the freeze' 'never one that failed'; do
  assert_contains "$body" "$clause" "repair: $clause"
done

# Controls: each broken copy must be caught.
sed '/`CHECK record` with/d' "$SK" >"$W/norecord"
in_order "$W/norecord"; assert_exit_code 1 $? "control: a repair that names no affected check is caught"
sed 's/`CHECK verify --push` must pass right before the push\.//' "$SK" >"$W/nopush"
in_order "$W/nopush"; assert_exit_code 1 $? "control: a push with no check is caught"
sed 's/\*\*A repair to documents or tests alone runs nothing\*\*/Every repair is verified/' "$SK" >"$W/always"
inert_free "$W/always"; assert_exit_code 1 $? "control: verifying every repair is caught"

report
