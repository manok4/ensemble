#!/usr/bin/env bash
# tests/lint/ensemble-pr-body.test.sh
#
# Three of the body's four sections are derived from artifacts that already
# exist when the PR opens: the commit list, the receipt, the plan path. Leaving
# the composition to prose meant retyping them, and retyping is where the Test
# plan section goes wrong.
#
# THE ASSERTION THAT MATTERS: with no test result, the body says so and offers
# nothing else. An agent holding a changed-file list and no result will write a
# plausible checklist, and a checkbox nobody executed reads to a reviewer
# exactly like one that passed. That is a claim without evidence, and it is
# worse than an empty section because it displaces the question.

set -u
SELF_DIR="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" && pwd)"
REPO_ROOT="$(cd "$SELF_DIR/../.." && pwd)"
. "$REPO_ROOT/tests/lib/assert.sh"
TEST_NAME="ensemble-pr-body"

B="$REPO_ROOT/skills/en-ship/scripts/ensemble-pr-body"
assert_file_exists "$B" "the pr-body helper exists"
[ -x "$B" ] && pass "the pr-body helper is executable" || fail "the pr-body helper is executable"

WORK=$(mktemp -d); trap 'rm -rf "$WORK"' EXIT
D="$WORK/repo"; mkdir -p "$D"
(
  cd "$D" && git init -q . && git config user.email t@example.com && git config user.name tester
  printf 'a\n' > a.txt && git add a.txt && git commit -qm "feat(x): add the thing"
  printf 'b\n' > b.txt && git add b.txt && git commit -qm "fix(x): correct the thing"
  printf 'c\n' > c.txt && git add c.txt && git commit -qm "docs(x): note the thing"
) >/dev/null 2>&1
# The helper finds the receipt script beside itself, so give it a real neighbour.
mkdir -p "$WORK/bin" && cp "$B" "$WORK/bin/" \
  && cp "$REPO_ROOT"/skills/en-ship/scripts/ensemble-{verification-receipt,verify-check} "$WORK/bin/"
BIN="$WORK/bin/ensemble-pr-body"

body() { OUT=$( cd "$D" && bash "$BIN" "$@" 2>&1 ); RC=$?; }

# --- no test result: say so, invent nothing -----------------------------------
body --base HEAD~2
assert_eq "0" "$RC" "a body generates without a test result"
printf '%s' "$OUT" | grep -qF "No test run recorded for this branch." \
  && pass "an absent test result is stated plainly" \
  || fail "the body must say no test run was recorded"
# The failure mode in one assertion: a checklist nobody ran.
printf '%s' "$OUT" | grep -qE '^\s*-?\s*\[[ x]\]' \
  && fail "the body invented a checkbox test plan with no result behind it" \
  || pass "no checkbox list is synthesised from the changed files"
printf '%s' "$OUT" | grep -qiE 'should pass|verify that|make sure' \
  && fail "the body wrote aspirational test prose instead of a result" \
  || pass "no aspirational test prose stands in for a result"

# --- a real test result is reported with its selection tier -------------------
body --base HEAD~2 --tests "4 targeted tests passed" --selection graph
printf '%s' "$OUT" | grep -qF "4 targeted tests passed" \
  && pass "a supplied test result appears" || fail "the test result must appear"
printf '%s' "$OUT" | grep -qF "selection: graph" \
  && pass "the selection tier travels into the body" \
  || fail "the selection tier must reach the reviewer"
printf '%s' "$OUT" | grep -qF "No test run recorded" \
  && fail "the no-result line must not appear alongside a result" \
  || pass "the no-result line is mutually exclusive with a result"

# --- the summary comes from commits, not from the diff ------------------------
body --base HEAD~2
printf '%s' "$OUT" | grep -qF "fix(x): correct the thing" \
  && pass "the summary defaults to the commit subjects" \
  || fail "the default summary must be the commit list"
body --base HEAD~2 --summary "one" --summary "two"
printf '%s' "$OUT" | grep -qF -- "- one" && printf '%s' "$OUT" | grep -qF -- "- two" \
  && pass "supplied summary bullets are used verbatim" \
  || fail "--summary must be usable more than once"
printf '%s' "$OUT" | grep -qF "fix(x): correct the thing" \
  && fail "a supplied summary must replace the commit list, not append to it" \
  || pass "a supplied summary replaces the commit list"

# --- the receipt section reflects reality -------------------------------------
body --base HEAD~2
printf '%s' "$OUT" | grep -qF "no verification receipt for this tree" \
  && pass "a tree with no receipt says so, rather than omitting the section" \
  || fail "an absent receipt must be reported, not hidden"
( cd "$D" && bash "$WORK/bin/ensemble-verification-receipt" write \
    --check full_suite=passed --check lint=passed --by en-build ) >/dev/null 2>&1
body --base HEAD~2
printf '%s' "$OUT" | grep -qF "full_suite, lint" \
  && pass "the receipt's checks are listed" || fail "the receipt's checks must be listed"
printf '%s' "$OUT" | grep -qF "recorded by: en-build" \
  && pass "the body names who recorded the evidence" \
  || fail "the writer must be named, so a skip is attributable"
printf '%s' "$OUT" | grep -qiF "CI does not trust this section" \
  && pass "the section says CI does not trust it" \
  || fail "the body must not let a reader read this as CI evidence"

assert_not_contains "$OUT" "carried" "an ordinary receipt says nothing about carrying"
( cd "$D" && RT="$WORK/bin/ensemble-verification-receipt" && echo false > t.test.sh && git add t.test.sh \
  && bash "$RT" suite-failed --base HEAD~2 --test t.test.sh && echo true > t.test.sh && bash "$RT" carry -- env KEY=private sh t.test.sh ) >/dev/null 2>&1
body --base HEAD~2
assert_contains "$OUT" "- full_suite carried: it ran on tree" "a carried suite is not shown as a run on this tree"
assert_contains "$OUT" 'only `t.test.sh` rerun here' "the rerun files are named"
assert_not_contains "$OUT" "KEY=private" "the local rerun command stays out of the PR"
( cd "$D" && git rm -qf t.test.sh )

# --- plan reference ------------------------------------------------------------
body --base HEAD~2 --plan docs/plans/completed/EN07-feature_x.md
printf '%s' "$OUT" | grep -qF "Closes plan: docs/plans/completed/EN07-feature_x.md" \
  && pass "a plan path becomes a Closes plan line" || fail "the plan path must be linked"
body --base HEAD~2
printf '%s' "$OUT" | grep -qF "Closes plan:" \
  && fail "a Closes plan line appeared with no plan" \
  || pass "no plan means no Closes plan line"

# --- usage ---------------------------------------------------------------------
body
assert_eq "2" "$RC" "a missing --base is a usage error"
body --base no-such-ref-xyz
assert_eq "2" "$RC" "an unresolvable base is a usage error, not an empty body"

# --- D142: a Risk-Override line opens the PR ----------------------------------------
BASE_SHA=$(cd "$D" && git rev-parse HEAD~2)
body --base "$BASE_SHA"
assert_contains "$OUT" "## Test plan" "the plain body still prints"
assert_not_contains "$OUT" "## Risk override" "commits with no override add no section"
body --base "$BASE_SHA" --overrides-only
assert_eq "" "$OUT" "--overrides-only prints nothing with no override"
( cd "$D" && printf 'd\n' > d.txt && git add d.txt \
  && git commit -qm "fix(auth): correct the expiry" -m "Risk-Override: auth: I know this touches refresh tokens, no plan" ) >/dev/null 2>&1
body --base "$BASE_SHA"
assert_contains "$OUT" '- `auth: I know this touches refresh tokens, no plan`' "an override quotes the user's words as a code span"
assert_eq "## Risk override" "$(printf '%s\n' "$OUT" | head -1)" "and opens the body"
# Git parses only a final paragraph of trailers. A `Fixes` line after this one
# would hide it from a trailer query, which would drop the gate with no error.
( cd "$D" && printf 'e\n' > e.txt && git add e.txt \
  && git commit -qm "fix(api): correct the field" -m "Risk-Override: api contract: rename it, no plan" -m "Fixes ABC-123" ) >/dev/null 2>&1
body --base "$BASE_SHA"
assert_contains "$OUT" '- `api contract: rename it, no plan`' "a line above a Fixes paragraph still counts"
assert_contains "$OUT" '- `auth: I know this touches refresh tokens, no plan`' "and every override on the branch is listed"
( cd "$D" && printf 'f\n' > f.txt && git add f.txt \
  && git commit -qm "fix(x): third" -m 'Risk-Override: auth: a `tick` <!-- open' ) >/dev/null 2>&1
body --base "$BASE_SHA" --overrides-only
assert_contains "$OUT" "- \`auth: a 'tick' <!-- open\`" "a backtick cannot break out of the code span"
assert_not_contains "$OUT" "## Summary" "--overrides-only prints that section alone"
# A carriage return can end a code span, which would let the rest open a comment.
( cd "$D" && printf 'g\n' > g.txt && git add g.txt \
  && git commit -qm "fix(x): fourth" -m "$(printf 'Risk-Override: auth: one\r\r<!-- two')" ) >/dev/null 2>&1
body --base "$BASE_SHA" --overrides-only
case "$OUT" in *"$(printf '\r')"*) fail "a carriage return must not reach the code span" ;; *) pass "a carriage return does not reach the code span" ;; esac
assert_contains "$OUT" '- `auth: one  <!-- two`' "and the line stays one code span"

# --- the verification record reaches the reviewer (EN56) ----------------------
V="$WORK/verify"; mkdir -p "$V/src" "$V/docs"
(
  cd "$V" && git init -q -b work . && git config user.email t@example.invalid && git config user.name tester
  echo one > src/app.py && git add -A && git commit -qm base
  echo two > src/app.py && git commit -qam "fix(x): change the thing"
) >/dev/null 2>&1
VC="$WORK/bin/ensemble-verify-check"
section() { ( cd "$V" && bash "$BIN" --base "${1:-HEAD~1}" 2>/dev/null ) | awk '/^## Verification$/{on=1; next} /^## /{on=0} on && NF'; }
assert_eq '- Not verified: missing' "$(section)" "a branch with no record says so, and keeps the section"
(
  cd "$V"
  echo '{"reason":"private note","required":{"C1":"prints two","C2":"Break: empty input"}}' | "$VC" record --base HEAD~1
  "$VC" begin --base HEAD~1; sleep 0.02
  run=.test-output/qa/$(date -u +%Y%m%dT%H%M%SZ); mkdir -p "$run"
  jq -n --arg r "${run##*/}" '{run_id:$r, flows:[
    {id:"C1",expected:"prints two",outcome:"Pass",observed:"two",expected_value:"two",command:"cat src/app.py"},
    {id:"C2",expected:"Break: empty input",outcome:"Skip",reason:"no server at 10.0.0.9"}]}' > "$run/flows.json"
  echo page > "$run/index.html"
  "$VC" settle --base HEAD~1 --page "$run/index.html"
) >/dev/null 2>&1
assert_eq '- Not verified: blocked' "$(section)" "a blocked check is never reported as verified"
( cd "$V" && "$VC" override --base HEAD~1 --words $'fine, `rm` it\r\x1b[31m closes #9' ) >/dev/null 2>&1
out=$(section)
assert_eq "- Not verified. Accepted by the user: \`fine, 'rm' it  [31m closes #9\`" "$out" "an override prints the user's words, with backticks and control characters gone"
(
  cd "$V"
  "$VC" begin --base HEAD~1; sleep 0.02
  while [ -e ".test-output/qa/$(date -u +%Y%m%dT%H%M%SZ)" ]; do sleep 0.1; done
  run=.test-output/qa/$(date -u +%Y%m%dT%H%M%SZ); mkdir -p "$run"
  jq -n --arg r "${run##*/}" '{run_id:$r, flows:[
    {id:"C2",expected:"Break: empty input",outcome:"Pass",observed:"usage, exit 2",comparison:"refused, as a user would expect",command:"./app"}]}' > "$run/flows.json"
  echo page > "$run/index.html"
  "$VC" settle --base HEAD~1 --page "$run/index.html"
) >/dev/null 2>&1
assert_eq '- verified (targeted): 2 checks, 0 carried from an earlier run' "$(section)" "a verified branch gives the depth and the counts"
whole=$( cd "$V" && bash "$BIN" --base HEAD~1 2>/dev/null )
assert_not_contains "$whole" ".test-output" "no local evidence path reaches the PR"
assert_not_contains "$whole" "private note" "the record's reason stays local"
(
  cd "$V"
  echo three > src/app.py && git commit -qam "fix(x): change it again"
  echo '{"reason":"C2 reads it","affected":["C2"]}' | "$VC" record --base HEAD~2
  "$VC" begin --base HEAD~2; sleep 0.02
  while [ -e ".test-output/qa/$(date -u +%Y%m%dT%H%M%SZ)" ]; do sleep 0.1; done
  run=.test-output/qa/$(date -u +%Y%m%dT%H%M%SZ); mkdir -p "$run"
  jq -n --arg r "${run##*/}" '{run_id:$r, flows:[
    {id:"C2",expected:"Break: empty input",outcome:"Pass",observed:"usage, exit 2",comparison:"refused, as a user would expect",command:"./app"}]}' > "$run/flows.json"
  echo page > "$run/index.html"
  "$VC" settle --base HEAD~2 --page "$run/index.html"
) >/dev/null 2>&1
assert_eq '- verified (targeted): 2 checks, 1 carried from an earlier run' "$(section HEAD~2)" "a check kept from an earlier run is counted as carried"
(
  cd "$V" && git checkout -qb notes && echo hi > docs/n.md && git add docs && git commit -qm "docs(x): add a note"
  echo '{"reason":"docs only","required":{}}' | "$VC" record --base HEAD~1
) >/dev/null 2>&1
assert_eq '- not applicable: nothing here changes what the product does' "$(section)" "a docs-only branch says verification did not apply"

report
