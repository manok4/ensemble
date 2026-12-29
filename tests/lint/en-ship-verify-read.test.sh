#!/usr/bin/env bash
# EN56 U6. /en-ship reads the verification record and never starts one. If it
# started one, an unverified branch would be tested at the last moment by the
# skill that is about to push it, and a verified one could be tested twice.
#
# The checks take a file, so the controls below run them on a broken copy.
set -u
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
. "$ROOT/tests/lib/assert.sh"
TEST_NAME="en-ship reads verification"
SHIP="$ROOT/skills/en-ship/SKILL.md"
LOOP="$ROOT/skills/en-loop/SKILL.md"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT

line() { grep -nE -- "$2" "$1" | head -1 | cut -d: -f1; }
reads_in_order() {
  local read check push cmd
  read=$(line "$1" '^7a\. \*\*Read the verification record'); check=$(line "$1" '^8\. \*\*Plan completion')
  push=$(line "$1" 'CHECK verify --push` must pass right before every push'); cmd=$(line "$1" 'git push -u origin <branch>')
  [ -n "$read" ] && [ -n "$check" ] && [ -n "$push" ] && [ -n "$cmd" ] \
    && [ "$read" -lt "$check" ] && [ "$check" -lt "$push" ] && [ "$push" -lt "$cmd" ]
}
# Every mention of the engine is for the user to run, never an instruction here.
never_starts() { ! grep -nE -- '([Rr]un|[Ii]nvoke|[Cc]all|[Uu]se|[Ff]ollow) `?/en-qa' "$1" | grep -vE 'The caller or the user runs' | grep -q .; }
step=$(grep -E '^7a\. ' "$SHIP")

reads_in_order "$SHIP"; assert_exit_code 0 $? "the record is read before the plan flip, and --push is checked before the push"
never_starts "$SHIP";   assert_exit_code 0 $? "Ship names /en-qa --verify and never starts it"
for clause in 'name `/en-qa --verify` for the user' 'Never start it here' 'Run `CHECK verify --freeze` right after step 8' \
              'never a `failed` one' 'en-ship: needs-input verification <verdict>: <reason>' 'at `none` there is nothing to run'; do
  assert_contains "$step" "$clause" "step 7a: ${clause:0:60}"
done
assert_contains "$(cat "$ROOT/skills/en-ship/CONTRACT.md")" 'en-ship: needs-input verification <verdict>: <reason>' "the contract carries the stop"

# /en-loop asks the same engine, so a verified branch costs it one script call.
plain_qa() { grep -nE '/en-qa`' "$1"; }
assert_eq "2" "$(grep -oF '/en-qa --verify`' "$LOOP" | wc -l | tr -d ' ')" "/en-loop calls /en-qa --verify in both places"
assert_eq "" "$(plain_qa "$LOOP")" "/en-loop never calls plain /en-qa"

# Controls: each broken copy must be caught.
sed 's/name `\/en-qa --verify` for the user/run `\/en-qa --verify`/' "$SHIP" >"$W/starts"
never_starts "$W/starts"; assert_exit_code 1 $? "control: a Ship that starts verification is caught"
sed 's/`CHECK verify --push` must pass right before every push, including repairs\.//' "$SHIP" >"$W/nopush"
reads_in_order "$W/nopush"; assert_exit_code 1 $? "control: a push with no check before it is caught"
awk '/CHECK verify --push` must pass/{held=$0; next} {print} /git push -u origin <branch>/{print held}' "$SHIP" >"$W/late"
reads_in_order "$W/late"; assert_exit_code 1 $? "control: a check below the push is caught"
sed 's/\/en-qa --verify`/\/en-qa`/' "$LOOP" >"$W/loop"
[ -n "$(plain_qa "$W/loop")" ]; assert_exit_code 0 $? "control: a plain /en-qa in the loop is caught"

report
