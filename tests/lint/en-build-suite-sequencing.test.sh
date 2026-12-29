#!/usr/bin/env bash
# tests/lint/en-build-suite-sequencing.test.sh
#
# From a measured 7h10m build (FR78, 2026-08-26). The full backend suite took
# 2h48m across TWELVE launches: three completed, one failed for a real reason,
# and eight were interrupted before producing a result.
#
# Peer review was not the bottleneck. The review agents took 27m of wall time
# and /en-simplify took 11m. The cost was sequencing: after-phase verification
# ran the full suite at every phase boundary, step 10.1 ran it again before
# simplify and review, and applying review findings required another. A
# four-phase build paid five times before review had said anything — on an
# implementation review was about to change.
#
# Three properties keep that from coming back, and each is a separate way the
# old shape wasted time:
#
#   ONE FULL RUN, LAST. After remediation, not before review.
#   TARGETED AT THE BOUNDARIES. Phase verification proves the phase, not the repo.
#   BATCHED REMEDIATION. Fix-verify-fix-verify pays a suite per partial fix.
#
# And the run is never interrupted. Eight discarded launches is where most of
# the 2h48m went; a suite that looks stalled is a finding about the project, not
# a reason to kill it and guess again.

set -u
SELF_DIR="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" && pwd)"
REPO_ROOT="$(cd "$SELF_DIR/../.." && pwd)"
. "$REPO_ROOT/tests/lib/assert.sh"
TEST_NAME="en-build suite sequencing"

SKILL="$REPO_ROOT/skills/en-build/SKILL.md"
LOOP="$REPO_ROOT/skills/en-build/references/unit-loop.md"
FOUNDATION="$REPO_ROOT/docs/foundation.md"

# --- 1. the full suite runs after review, not before ---
gate=$(grep -n 'Cheap gate: lint + typecheck only' "$SKILL" | head -1 | cut -d: -f1)
rev=$(grep -n 'Branch-level Outside Voice review' "$SKILL" | head -1 | cut -d: -f1)
full=$(grep -n '\*\*The full suite, once\.\*\*' "$SKILL" | head -1 | cut -d: -f1)
if [ -n "$gate" ] && [ -n "$rev" ] && [ -n "$full" ] \
   && [ "$gate" -lt "$rev" ] && [ "$rev" -lt "$full" ]; then
  pass "the full suite runs after review (gate=$gate review=$rev suite=$full)"
else
  fail "the full suite must run after review remediation" \
       "gate=$gate review=$rev suite=$full — running it first pays for it three times"
fi

# --- 1b. verification sits between review and the suite (EN56) ---
# Its fixes are app code, so a suite that ran first would have proved a tree
# that no longer exists. The commit carries the verdict, so it comes last.
in_sequence() { # <SKILL.md>
  local last=0 line text
  for text in 'Branch-level Outside Voice review' '**10.3a. Verify the work.**' '**The full suite, once.**' \
              'Commit the simplify + review changes' 'End-of-build evidence audit'; do
    line=$(grep -nF -- "$text" "$1" | head -1 | cut -d: -f1)
    [ -n "$line" ] && [ "$line" -gt "$last" ] || return 1
    last=$line
  done
}
in_sequence "$SKILL" && pass "review, verify, suite, commit, audit" \
  || fail "the post-build order must be review, verify, suite, commit, audit"
moved=$(mktemp)
awk '/\*\*10\.3a\. Verify the work\.\*\*/{held=$0; next} {print} /\*\*The full suite, once\.\*\*/{print held}' "$SKILL" > "$moved"
in_sequence "$moved" && fail "control: verification below the suite is caught" \
  || pass "control: verification below the suite is caught"
rm -f "$moved"

# --- 2. step 10.1 is cheap, and says so ---
if grep -qiE 'The full suite does not run here' "$SKILL"; then
  pass "the pre-review gate is explicitly not the full suite"
else
  fail "the pre-review gate must state that the full suite does not run there"
fi

# --- 3. phase boundaries are targeted ---
# D108 moved this from a phase boundary to the 9f checkpoint, which fires before
# the first irreversible unit (D131 dropped the end-of-build one). Targeted.
if grep -qiE 'tests covering everything built so far' "$LOOP" \
   && grep -qF 'ensemble-unit-verify" --unit checkpoint' "$SKILL"; then
  pass "the checkpoint is targeted, not the full suite"
else
  fail "the 9f checkpoint must be targeted" \
       "a build otherwise pays for the full suite at every checkpoint before review"
fi

# --- 4. remediation is batched ---
if grep -qiE 'Apply every finding in one batch, then verify once' "$SKILL"; then
  pass "review findings are applied in one batch"
else
  fail "review findings must be applied in one batch" \
       "fix-verify-fix-verify pays a full suite per partial fix"
fi

# --- 5. a running suite is never killed ---
if grep -qiE 'Do not interrupt a running suite' "$SKILL" \
   && grep -qiE 'reported, not killed and retried' "$SKILL"; then
  pass "a slow suite is reported rather than interrupted"
else
  fail "a running suite must never be killed and retried" \
       "eight of twelve FR78 launches were discarded that way"
fi

# --- 6. the trade is recorded, with its cost ---
# A latency change that drops a check without naming what it gives up is one
# nobody can re-litigate on the evidence.
if grep -qE '^- \*\*D53\.' "$FOUNDATION" && grep -qiE 'What this costs' "$FOUNDATION"; then
  pass "D53 records the sequencing change and what it gives up"
else
  fail "foundation must record D53 with its cost"
fi

# --- 7. the layer that paid for the suite records that it did (EN15 U2) ------
# Four layers verified the same tree on a measured PR and none could see the
# others. en-build is the one that pays for the full suite, so it is the one
# that writes the receipt the others read.
EN_BUILD_SKILL="$REPO_ROOT/skills/en-build/SKILL.md"

if grep -qF 'ensemble-verification-receipt" write' "$EN_BUILD_SKILL"; then
  pass "en-build writes a verification receipt"
else
  fail "en-build writes a verification receipt"
fi

# Ordering: the write must come after the suite, not before it. A receipt
# written first would vouch for a run that had not happened.
suite_line=$(grep -n 'The full suite, once' "$EN_BUILD_SKILL" | head -1 | cut -d: -f1)
write_line=$(grep -n 'On success, write a verification receipt' "$EN_BUILD_SKILL" | head -1 | cut -d: -f1)
commit_line=$(grep -n 'Commit the simplify + review changes' "$EN_BUILD_SKILL" | head -1 | cut -d: -f1)
if [ -n "$suite_line" ] && [ -n "$write_line" ] && [ -n "$commit_line" ] \
   && [ "$suite_line" -lt "$write_line" ] && [ "$write_line" -lt "$commit_line" ]; then
  pass "the receipt is written after the suite and before the commit trailers"
else
  fail "the receipt is written after the suite and before the commit trailers" \
       "suite=$suite_line write=$write_line commit=$commit_line"
fi

# Two properties that keep the receipt an optimisation rather than a new way to
# fail a build, and keep "a receipt exists" equivalent to "something passed".
PB="$REPO_ROOT/skills/en-build/references/post-build-protocol.md"   # step 10 detail moved here (D107)
if grep -qF 'Only on a passing suite, and never fatal' "$EN_BUILD_SKILL" "$PB"; then
  pass "the receipt is written only on a pass, and a failed write is not fatal"
else
  fail "the receipt is written only on a pass, and a failed write is not fatal"
fi

# --- 7. one test run after the units, not four (D131) ---
# Simplify and review each re-ran the branch's tests minutes before 10.4 ran the
# full suite on the same tree, and the 9f checkpoint ran once more at the end.
if grep -qF '/en-simplify --defer-tests' "$SKILL" && grep -qE 'en-review --cross --mode headless --base <merge-base> --defer-tests' "$SKILL" \
   && grep -qF 'en-review --verify <envelope-path> --mode headless --defer-tests' "$SKILL"; then
  pass "simplify and review defer their tests to the 10.4 suite"
else
  fail "en-build must pass --defer-tests to /en-simplify and /en-review" "they re-test the tree 10.4 is about to test"
fi
if grep -qiE 'once after the last unit commits' "$SKILL" "$LOOP"; then
  fail "the end-of-build checkpoint is gone" "10.4 runs the suite minutes later"
else
  pass "the 9f checkpoint runs before the risk only"
fi
# --- 8. a test-only fix after a failed suite does not pay for it twice (D158) ---
suite_step=$(sed -n '/\*\*The full suite, once\.\*\*/p' "$SKILL")
for clause in 'let every suite finish' 'leaf test files' 'ensemble-verification-receipt carry' 'When the suite fails'; do
  assert_contains "$suite_step" "$clause" "the suite step carries: $clause"
done
recovery=$(awk '/^## When the suite fails/{on=1} /^## Once the suite passes/{on=0} on' "$PB")
for clause in 'suite-failed --base' 'carry -- <test command>' 'Never weaken an assertion' 'run the full suite again' 'Leave out `full_suite`'; do
  assert_contains "$recovery" "$clause" "the recovery steps carry: $clause"
done

PRC="$REPO_ROOT/skills/en-review/references/post-review-check.md"
grep -qF 'write no receipt' "$PRC" && grep -qF -- '--defer-tests' "$PRC" \
  && pass "a deferred post-review check writes no receipt for tests it did not run" \
  || fail "a deferred post-review check must write no receipt"

report
