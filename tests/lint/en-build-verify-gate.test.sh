#!/usr/bin/env bash
# EN56 U4. /en-build verifies the work before the one full suite, and the audit
# fails without a result. The step is prose, so what makes it hold is the trailer
# and the flag that reads it. tests/peer-resolution-trailer/ tests that helper.
#
# The checks take a directory, so the controls below run them on a broken copy.
set -u
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
. "$ROOT/tests/lib/assert.sh"
TEST_NAME="en-build verify gate"
B="$ROOT/skills/en-build"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT

line() { grep -F -- "$2" "$1/SKILL.md" | head -1; }
runs_engine() { line "$1" '10.3a. Verify the work.' | grep -qF -- '/en-qa --verify --plan <plan> --base <merge-base>'; }
audited()     { line "$1" 'End-of-build evidence audit' | grep -qF -- '--require-simplify --require-verify --json'; }
trailer()     { line "$1" 'Commit the simplify + review changes' | grep -F -- 'verify-verdict:' | grep -qF 'ensemble-verify-check verdict'; }
reported()    { grep -qE '^\| `verify_pass:` \|' "$1/SKILL.md" && grep -qE '^verify_pass: ' "$1/references/build-reporting.md" \
                  && grep -qE '^\| `verify_pass` \|' "$1/CONTRACT.md"; }

runs_engine "$B"; assert_exit_code 0 $? "10.3a runs the one engine on the plan and base"
audited "$B";     assert_exit_code 0 $? "the audit requires a verdict"
trailer "$B";     assert_exit_code 0 $? "the verdict trailer is copied from the helper"
reported "$B";    assert_exit_code 0 $? "summary, report shape and contract carry verify_pass"

PB=$(cat "$B/references/post-build-protocol.md")
for clause in 'After two rounds with a check still failing, stop as a failed build' \
              'add a regression test that fails without the fix' \
              'Over roughly 30 lines' \
              'never accept a `failed` check' \
              'Never write those words for them' \
              'commit at 10.5 with the verdict as it stands, so that the audit cannot pass, and end with `needs-decision: verify: <reason>`' \
              'commit it on its own, by path, ahead of the commit that carries the trailers' \
              '**When 10.4 fails and its fix changes app code**'; do
  assert_contains "$PB" "$clause" "protocol: ${clause:0:60}"
done
assert_contains "$(cat "$B/references/build-preflight.md")" 'the first of `review_verdict_commits`, which lists the newest first, is `HEAD`' "a resume compares HEAD with the newest verdict commit"
next=$(grep -F 'Suggest next' "$B/SKILL.md")
assert_contains "$next" '`/en-ship`' "the next step is Ship"
assert_not_contains "$next" '/en-qa' "no second QA run is suggested"
[ ! -e "$B/scripts/ensemble-browser-check" ] && [ ! -e "$B/references/browser-check.md" ] \
  && pass "the old browser record is gone" || fail "the old browser record is gone"

# Controls: each broken copy must be caught.
broken() { rm -rf "$W/b"; cp -R "$B" "$W/b"; sed "$1" "$B/SKILL.md" > "$W/b/SKILL.md"; }
broken '/10\.3a\. Verify the work/d';   runs_engine "$W/b"; assert_exit_code 1 $? "control: a missing step is caught"
broken 's/ --require-verify//';         audited "$W/b";     assert_exit_code 1 $? "control: an audit without the flag is caught"
broken 's/`verify-verdict:`//';         trailer "$W/b";     assert_exit_code 1 $? "control: a commit without the trailer is caught"
broken '/^| `verify_pass:` |/d';        reported "$W/b";    assert_exit_code 1 $? "control: a summary without the line is caught"

report
