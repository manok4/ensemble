#!/usr/bin/env bash
# One branch from Build to a manual /en-qa to Ship starts the app once and runs
# the full suite once (EN56). The start script and the suite each append a line
# to a log, and the commands come out of the skill files, so a changed command
# breaks this test instead of passing beside it. The calls between them are
# written here, and tests/lint/en-qa-verify-mode.test.sh pins the early stop.
set -u
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
. "$ROOT/tests/lib/assert.sh"
TEST_NAME="a branch is verified once"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
export ENSEMBLE_ANALYTICS_DIR="$TMP/analytics"
# Rows tagged as test runs are left out of the reports read below.
unset ENSEMBLE_RUN_LEDGER ENSEMBLE_METRICS ENSEMBLE_TEST_RUNNER

# --- what the skills say to run --------------------------------------------

# The arguments a skill gives a bundled script, from the one line that names them.
args_of() { # <skill> <file> <script> <fragment>
  local line
  line=$(grep -oE "$3\"? $4[^\`]*" "$SKILLS/en-$1/$2" | head -1)
  [ -n "$line" ] || { echo "no '$3 $4' in en-$1/$2" >>"$TMP/missing"; return 1; }
  line=${line#"$3"}; printf '%s\n' "${line#\"}"
}
# The CHECK actions a file names, in the order it numbers them.
actions_in() { grep -oE '^[0-9]+\. \*\*`CHECK [a-z]+' "$1" | sed 's/.*CHECK //' | tr '\n' ' '; }

run() { # <skill> <script> <args...>
  bash "$SKILLS/en-$1/scripts/$2" "${@:3}"
}
check() { run "$1" ensemble-verify-check "${@:2}" --base refs/remotes/origin/main; }

# --- the repo under test ----------------------------------------------------

commit() { git add -A && git commit -qm "$1"; }
repo() {
  LOG="$TMP/$1.log"
  mkdir "$LOG" "$TMP/$1" && cd "$TMP/$1" || exit 1
  : >"$LOG/starts"; : >"$LOG/suites"
  git init -q -b main
  git config user.name tester
  git config user.email verify@example.invalid
  printf '.test-output/\n' >.gitignore
  printf 'echo start >>"%s/starts"\ncat app/total\n' "$LOG" >start.sh
  printf 'echo suite >>"%s/suites"\n' "$LOG" >suite.sh
  printf '%s\n' '- **Lint:** `<unset>`' '- **Typecheck:** `<unset>`' '- **Test:** `sh suite.sh`' >AGENTS.md
  mkdir app docs; echo 8 >app/total; echo one >docs/a.md
  commit base
  git update-ref refs/remotes/origin/main HEAD
  git symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/main
  git switch -qc work
  echo 13 >app/total
  commit 'count the quantity'
}
lines() { grep -c . "$LOG/$1"; }

# --- the skills, as a caller drives them ------------------------------------

# The verifier: start the app, look, write one row for each open check.
verifier() {
  local id seen
  while id=$(date -u +%Y%m%dT%H%M%SZ); [ -e ".test-output/qa/$id" ]; do sleep 0.1; done
  RUN=".test-output/qa/$id"
  mkdir -p "$RUN"
  seen=$(sh start.sh)
  check qa ready >/dev/null
  check qa show | jq --arg id "$id" --arg seen "$seen" '{run_id: $id, flows: [.checks | to_entries[]
    | select(.value.status == "open") | {id: .key, expected: .value.expected, outcome: "Pass",
      observed: $seen, command: "sh start.sh"} + (if $seen == "13" then {expected_value: "13"} else {outcome: "Fail", reason: "wrong total"} end)
      + (if .key == env.BLOCK then {outcome: "Skip", reason: "no login"} else {} end)]}' >"$RUN/flows.json"
  run qa ensemble-qa-evidence page --run-dir "$RUN" >/dev/null
}
# /en-qa --verify, which Build and a repair both call.
en_qa_verify() {
  check qa depth >/dev/null
  check qa verify >/dev/null 2>&1 && return 0
  case $(check qa verdict | jq -r .verdict) in
    stale|verified) check qa record <<<'{"reason":"changed","affected":"all"}' >/dev/null ;;
  esac
  check qa begin >/dev/null 2>&1 || {
    check qa record <<<'{"reason":"changed","affected":"all"}' >/dev/null && check qa begin >/dev/null; } || return 1
  verifier && check qa settle --page "$RUN/index.html" >/dev/null
}
en_build() {
  local args
  check build record <<<'{"reason":"the plan","required":{"C1":"total prints 13","C2":"Break: a second read still prints 13"}}' >/dev/null
  # With no one to ask, a blocked check still gets its suite and its commit.
  en_qa_verify || [ "$(check build verdict | jq -r .verdict)" = blocked ] || return 1
  sh suite.sh
  args=$(args_of build references/post-build-protocol.md ensemble-verification-receipt 'write --check full_suite=passed') || return 1
  # Lint and typecheck did not run here, so they are left out as the text says.
  args=$(sed -E 's/ --check (lint|typecheck)=passed//g; s/<default-branch>/main/' <<<"$args")
  # shellcheck disable=SC2086
  run build ensemble-verification-receipt $args >/dev/null
  gate
}
# Step 10.5's commit and step 10.6's audit.
gate() {
  git commit -q --allow-empty -m 'chore: record the build' -m "$(cat <<EOF
review-verdict: {"verdict":"approve","reviewer":"cross-agent","mode":"headless","units_covered":["U1"],"findings_count":0}
simplify-verdict: {"outcome":"not_applicable","reason":"trivial","findings_count":0,"units_covered":["U1"]}
verify-verdict: $(check build verdict)
EOF
)"
  audit
}
audit() {
  local args
  args=$(args_of build SKILL.md ensemble-verify-peer-evidence '--branch-coverage') || return 1
  # shellcheck disable=SC2086
  run build ensemble-verify-peer-evidence ${args/<merge-base>/origin/main} >"$TMP/audit"
}
# The same command again: build-preflight.md's *When only verification is open*.
only_verify_open() {
  audit
  jq -e --arg head "$(git rev-parse HEAD)" '(.covered_units | index("U1")) and .branch_review_pass == "completed"
    and (.simplify_pass | IN("completed", "not_applicable")) and (.verify_pass | IN("blocked", "missing"))
    and .review_verdict_commits[0] == $head' "$TMP/audit" >/dev/null && git diff --quiet HEAD
}
resume_build() {
  local args
  only_verify_open || return 1
  "$@" || return 1
  args=$(args_of build references/build-preflight.md ensemble-verification-receipt 'verify --requires lint,typecheck,full_suite') || return 1
  # shellcheck disable=SC2086
  run build ensemble-verification-receipt $args >/dev/null || sh suite.sh
  gate
}
# A person runs plain /en-qa on the same branch.
manual_qa() {
  local args
  args=$(args_of qa SKILL.md ensemble-verify-check 'verify') || return 1
  # shellcheck disable=SC2086
  check qa $args >/dev/null 2>&1 && return 0
  check qa record <<<'{"reason":"by hand","affected":"all"}' >/dev/null
  check qa begin >/dev/null && verifier && check qa settle --page "$RUN/index.html" >/dev/null
}
en_ship() {
  local args
  args=$(args_of ship SKILL.md ensemble-verification-receipt 'verify --requires lint,typecheck,full_suite') || return 1
  # shellcheck disable=SC2086
  run ship ensemble-verification-receipt $args >/dev/null || sh suite.sh
  check ship verify >/dev/null 2>"$TMP/refusal" || return 1
  check ship verify --freeze >/dev/null && check ship verify --push >/dev/null
}

# --- the order the files give -----------------------------------------------

SKILLS="$ROOT/skills"
assert_eq "depth verify verdict begin " "$(actions_in "$SKILLS/en-qa/references/verify-mode.md")" "the replay follows verify mode's own steps"
for named in '`CHECK verify` at exit 0 goes on' '`CHECK verify --freeze` right after step 8' '`CHECK verify --push` must pass right before every push'; do
  grep -qF "$named" "$SKILLS/en-ship/SKILL.md" && pass "Ship still says: $named" || fail "Ship no longer says: $named"
done
build=$(cat "$SKILLS/en-build/SKILL.md")
case "$build" in
  *'**10.3a. Verify the work.**'*'**The full suite, once.**'*) pass "Build verifies before its one full suite" ;;
  *) fail "Build must verify before its one full suite" ;;
esac

# --- the replays ------------------------------------------------------------

repo plain
en_build && manual_qa && en_ship
assert_exit_code 0 "$?" "an unchanged branch goes from Build to a manual /en-qa to Ship"
assert_eq "1 1" "$(lines starts) $(lines suites)" "one app start and one full suite on the way"
assert_eq verified "$(jq -r .verify_pass "$TMP/audit")" "Build's audit accepts the trailer that the helper printed"
assert_eq "secret-scan: clean" "$(run ship ensemble-secret-scan --outgoing origin/main)" "and Ship's secret scan has no question about it"

repo moved
en_build && manual_qa
echo two >docs/a.md && commit 'docs: say more'
other=$(git commit-tree -p origin/main -m 'another merge' "$(git rev-parse 'origin/main^{tree}')")
git update-ref refs/remotes/origin/main "$other"
en_ship
assert_exit_code 0 "$?" "a docs commit and a moved base still ship"
assert_eq 1 "$(lines starts)" "and the app is not started again"

repo changed
en_build
echo 14 >app/total && commit 'change the total'
en_ship
assert_exit_code 1 "$?" "Ship refuses app code that changed after Build"
assert_contains "$(cat "$TMP/refusal")" 'app/total' "and names the changed path"
echo 13 >app/total && echo x >app/other && commit 'repair'
check fix record <<<'{"reason":"the repair reaches the total","affected":["C1"]}' >/dev/null
before=$(check qa show | jq -r .checks.C2.run)
en_qa_verify
assert_exit_code 0 "$?" "one affected check is verified again"
assert_eq "pass true $before" "$(check qa show | jq -r '.checks.C2 | "\(.status) \(.carried) \(.run)"')" "the other check is carried from the first run"
assert_eq "$(basename "$RUN")" "$(check qa show | jq -r .checks.C1.run)" "the affected one holds the second run's result"
en_ship
assert_exit_code 0 "$?" "and the repaired branch ships"

repo lost
en_build && rm -r .test-output
check ship verify >/dev/null 2>&1; assert_exit_code 1 "$?" "a verified branch without its evidence is refused"
assert_eq verified "$(check qa verdict | jq -r .verdict)" "though its verdict still reads verified"
en_qa_verify && en_ship
assert_exit_code 0 "$?" "verify mode runs it again and it ships"
assert_eq "2 0" "$(lines starts) $(check qa verdict | jq .carried)" "with every check run and none carried"

# A check nobody could run, then the same build command once someone can answer.
accept() { check build override --words 'fine, I tried it' "$@" >/dev/null; }
repo accepted
BLOCK=C2 en_build; assert_exit_code 1 "$?" "a blocked check fails the build's audit"
assert_eq blocked "$(jq -r .verify_pass "$TMP/audit")" "and the audit says why"
resume_build accept; assert_exit_code 0 "$?" "the user's words finish that build"
assert_eq "overridden 1 1" "$(jq -r .verify_pass "$TMP/audit") $(lines starts) $(lines suites)" "with no second start and no second suite"
en_ship; assert_exit_code 0 "$?" "and it ships"

repo cleared
BLOCK=C2 en_build
first=$(check qa show | jq -r .checks.C1.run)
resume_build en_qa_verify; assert_exit_code 0 "$?" "a cleared cause finishes that build"
assert_eq "verified 2 1 $first" "$(jq -r .verify_pass "$TMP/audit") $(lines starts) $(lines suites) $(check qa show | jq -r .checks.C1.run)" \
  "only the open check runs again, and the suite does not"

repo twice
BLOCK=C2 en_build
resume_build true; assert_exit_code 1 "$?" "a cause that was not cleared leaves the build open"
resume_build accept; assert_exit_code 0 "$?" "and it resumes again, now with two verdict commits on the branch"
assert_eq "1 1" "$(lines starts) $(lines suites)" "still with one start and one suite"

repo unsettled
BLOCK=C2 en_build
check build record <<<'{"reason":"a new check","required":{"C3":"total stays 13 after a restart"}}' >/dev/null && gate
assert_eq missing "$(jq -r .verify_pass "$TMP/audit")" "a check with no result reads as missing"
resume_build accept --unverified; assert_exit_code 0 "$?" "and the user's words finish that build too"

repo edited
BLOCK=C2 en_build
echo x >>app/total
only_verify_open; assert_exit_code 1 "$?" "an unstaged edit is built and reviewed as usual"
git checkout -q app/total
only_verify_open; assert_exit_code 0 "$?" "control: without the edit it resumes"
echo x >app/other && commit 'more work'
only_verify_open; assert_exit_code 1 "$?" "so is work added after that commit"

# Nobody recorded what the fix reaches, as when Ship stopped and the user fixed it.
repo unrecorded
echo 12 >app/total && commit 'a wrong total'
check build record <<<'{"reason":"the plan","required":{"C1":"total prints 13","C2":"Break: a second read still prints 13"}}' >/dev/null
en_qa_verify; assert_exit_code 1 "$?" "a wrong total fails"
echo 13 >app/total && commit fix
en_qa_verify; assert_exit_code 0 "$?" "a fix nobody recorded can still be verified"

# --- it is counted ----------------------------------------------------------

repo counted
ledger=$(run qa ensemble-run-metrics start --skill en-qa)
en_build
echo x >app/other && commit 'a repair'
check fix record <<<'{"reason":"repair","affected":["C1"]}' >/dev/null
en_qa_verify
run qa ensemble-run-metrics finish "$ledger" >/dev/null
row=$(tail -1 "$ENSEMBLE_ANALYTICS_DIR/counted.jsonl")
assert_eq '[["verified","targeted",2,0,1],["verified","targeted",2,1,2]]' \
  "$(jq -c '[.detail.verifications[] | [.verdict,.depth,.checks,.carried,.run]]' <<<"$row")" "each verification is one event, and the second is a repeat"
assert_eq true "$(jq '[.detail.verifications[] | (.ready_s | type), (.seconds | type)] | all(. == "number")' <<<"$row")" "with the time to the first answer and in all"
case "$row" in *work*|*app/*) fail "the rollup must hold no branch and no path" "$row" ;; *) pass "the rollup holds no branch and no path" ;; esac
echo '{"run_id":"old","skill":"en-qa","detail":{"receipts":[]}}' >>"$ENSEMBLE_ANALYTICS_DIR/counted.jsonl"
report_json=$("$ROOT/bin/ensemble-metrics" --repo counted --verification --json)
assert_eq '[2,1,0.5,{"verified":2},{"targeted":2},2]' \
  "$(jq -c '[.verifications,.repeats,.repeat_share,.verdicts,.depths,.seconds.n]' <<<"$report_json")" "the report takes the repeat share from the rows that have events"
assert_contains "$("$ROOT/bin/ensemble-metrics" --repo counted --verification)" '1 of them a repeat on the same branch (50%)' "and prints it"

# A docs-only branch is one event that ran nothing.
repo inert
git reset -q --hard origin/main && echo two >docs/a.md && commit 'docs only'
ledger=$(run qa ensemble-run-metrics start --skill en-qa)
check qa record <<<'{"reason":"only docs changed","required":{}}' >/dev/null
run qa ensemble-run-metrics finish "$ledger" >/dev/null
assert_eq '["not-applicable","none",0,0,null]' \
  "$(jq -c '.detail.verifications[0] | [.verdict,.depth,.checks,.run,.ready_s]' "$ENSEMBLE_ANALYTICS_DIR/inert.jsonl")" "nothing to verify is counted, with no app start"
# Metrics never decide a verification.
mkdir "$TMP/lone" && cp "$SKILLS/en-qa/scripts/ensemble-verify-check" "$TMP/lone/"
"$TMP/lone/ensemble-verify-check" record --base refs/remotes/origin/main <<<'{"reason":"only docs changed","required":{}}' >/dev/null
assert_exit_code 0 "$?" "a missing metrics helper blocks nothing"

# --- the control ------------------------------------------------------------

# With proof that never holds, the same replay starts the app twice.
mkdir "$TMP/skills" && for s in build qa ship; do cp -R "$ROOT/skills/en-$s" "$TMP/skills/"; done
SKILLS="$TMP/skills"
for s in build qa ship; do
  tool="$SKILLS/en-$s/scripts/ensemble-verify-check"
  sed 's/^ACCEPTED = .*/ACCEPTED = ()/' "$tool" >"$tool.new" && chmod +x "$tool.new" && mv "$tool.new" "$tool"
done
grep -qx 'ACCEPTED = ()' "$SKILLS/en-qa/scripts/ensemble-verify-check" || fail "the control did not change the rule"
repo control
en_build; manual_qa; en_ship
[ "$(lines starts)" -gt 1 ] && pass "a proof that never holds starts the app again, so the count above can fail" \
  || fail "the control still shows one start" "$(lines starts)"
[ ! -e "$TMP/missing" ] && pass "every command came from a skill file" || fail "a skill file no longer names a command" "$(cat "$TMP/missing")"
report
