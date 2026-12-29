#!/usr/bin/env bash
# EN56 U2. `/en-qa --verify` must decide the depth and look for standing proof
# before it starts anything, and must open the attempt before the agent exists.
# A manual run on a verified branch must stop before the system checks.
#
# The checks take a file, so the controls below run them on a broken copy.
set -u
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
. "$ROOT/tests/lib/assert.sh"
TEST_NAME="en-qa verify mode"
MODE="$ROOT/skills/en-qa/references/verify-mode.md"
SKILL="$ROOT/skills/en-qa/SKILL.md"
AGENTS="$ROOT/skills"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT

# Line of the first numbered step holding the text.
step() { grep -nE '^[0-9]+\. ' "$1" | grep -F -- "$2" | head -1 | cut -d: -f1; }
in_order() { # file, texts... : each is a numbered step, in this order
  local file=$1 last=0 line text
  shift
  for text in "$@"; do
    line=$(step "$file" "$text")
    [ -n "$line" ] && [ "$line" -gt "$last" ] || { echo "$text"; return 1; }
    last=$line
  done
}
mode_order() { in_order "$1" '`CHECK depth`' '`CHECK verify`' '`stale`' '`CHECK begin`' 'Dispatch `verifier`' 'CHECK settle --page'; }
stops_early() {
  local stop phase
  stop=$(grep -n 'already verified' "$1" | head -1 | cut -d: -f1)
  phase=$(grep -n 'Phase 1 — system checks' "$1" | head -1 | cut -d: -f1)
  [ -n "$stop" ] && [ -n "$phase" ] && [ "$stop" -lt "$phase" ]
}

mode_order "$MODE" >/dev/null; assert_exit_code 0 $? "depth, standing proof, stale, begin, dispatch, settle"
stops_early "$SKILL"; assert_exit_code 0 $? "a verified branch stops before the system checks"
stop_line=$(grep 'already verified' "$SKILL" | head -1)
for flag in --deeper --flow --all-flows; do
  assert_contains "$stop_line" "$flag" "$flag goes on past the stop"
done
assert_contains "$(grep 'Phase 1 — system checks' "$SKILL")" "--requires lint,typecheck,full_suite --project-checks" "the system checks ask for a receipt first"
assert_contains "$(cat "$MODE")" 'verify: <verdict>; checks: <p> pass, <f> fail, <b> blocked; runs: <n>; page: <path or none>' "the last line callers read"

# Controls: each broken copy must be caught.
python3 - "$MODE" "$W" <<'PY'
import re, sys
text = open(sys.argv[1]).read()
steps = re.findall(r"^\d+\. .*$", text, re.M)
dispatch = next(s for s in steps if "Dispatch `verifier`" in s)
verify = next(s for s in steps if "`CHECK verify`" in s)
open(sys.argv[2] + "/early", "w").write(text.replace(dispatch, "").replace(verify, dispatch + "\n" + verify))
begin = next(s for s in steps if "`CHECK begin`" in s)
stale = next(s for s in steps if "`stale`" in s)
open(sys.argv[2] + "/late-stale", "w").write(text.replace(stale, "").replace(begin, begin + "\n" + stale))
PY
mode_order "$W/early" >/dev/null; assert_exit_code 1 $? "control: a dispatch above verify is caught"
mode_order "$W/late-stale" >/dev/null; assert_exit_code 1 $? "control: a stale branch below begin is caught"
sed '/already verified/d' "$SKILL" >"$W/skill"
stops_early "$W/skill"; assert_exit_code 1 $? "control: a missing stop is caught"

report
