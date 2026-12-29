#!/usr/bin/env bash
# tests/evals/grade.test.sh
#
# Offline tests for tests/evals/grade and the run-behavioral dispatch (EN25 U5).
# Behavioral runs spend real tokens and never run in CI; their grader does, here,
# against recorded outputs, so a grading bug cannot hide behind the cost of a run.

set -u
SELF_DIR="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" && pwd)"
REPO_ROOT="$(cd "$SELF_DIR/../.." && pwd)"
. "$REPO_ROOT/tests/lib/assert.sh"
TEST_NAME="behavioral eval grader"

G="$REPO_ROOT/tests/evals/grade"
RB="$REPO_ROOT/tests/evals/run-behavioral"
CASES="$REPO_ROOT/tests/evals/behavioral"
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT

field() {  # $1=json $2=python expression over d
  printf '%s' "$1" | python3 -c "import json,sys; d=json.load(sys.stdin); print($2)" 2>/dev/null
}
envelope() {  # $1=file, $2=findings json array, [$3=personas json array]
  printf 'preamble\n{"verdict":"revise","personas":%s,"findings":%s,"sub_threshold_findings":[]}\n' "${3:-[\"correctness\"]}" "$2" > "$1"
}
expect() {  # $1=file, $2=defects json, $3=bars json, [$4=personas_include]
  printf '{"version":1,"kind":"review","invocation":"/ensemble:en-review","defects":%s,"bars":%s%s}\n' \
    "$2" "$3" "${4:+,\"personas_include\":$4}" > "$1"
}

TWO='[{"file":"src/a.js","lines":[10,10],"min_severity":"P2"},{"file":"src/a.js","lines":[20,22],"min_severity":"P2"}]'

# --- happy path: the recorded sample for review-logic ------------------------------
out=$("$G" review "$CASES/review-logic/expect.json" "$REPO_ROOT/tests/evals/fixtures/review-output-sample.txt"); rc=$?
assert_exit_code 0 "$rc" "the recorded review-logic sample passes"
assert_eq "1.0" "$(field "$out" 'd["recall"]')" "both planted defects are found"
assert_eq "0.67" "$(field "$out" 'round(d["precision"],2)')" "the unmatched finding lowers precision"

# --- edge cases: line slack, severity floor, one finding per defect ------------------
expect "$T/e.json" "$TWO" '{"min_recall":1.0}'
envelope "$T/o.txt" '[{"severity":"P1","location":"src/a.js:10"},{"severity":"P1","location":"src/a.js:27"}]'
out=$("$G" review "$T/e.json" "$T/o.txt"); rc=$?
assert_eq "0.5" "$(field "$out" 'd["recall"]')" "a finding 5 lines past the range does not match"
assert_exit_code 1 "$rc" "partial recall under min_recall 1.0 fails"
expect "$T/e.json" "$TWO" '{"min_recall":0.5}'
"$G" review "$T/e.json" "$T/o.txt" >/dev/null; rc=$?
assert_exit_code 0 "$rc" "the same partial recall passes at min_recall 0.5"

expect "$T/e.json" "$TWO" '{"min_recall":0.5}'
envelope "$T/o.txt" '[{"severity":"P3","location":"src/a.js:10"}]'
out=$("$G" review "$T/e.json" "$T/o.txt")
assert_eq "0.0" "$(field "$out" 'd["recall"]')" "a finding below min_severity does not match"

envelope "$T/o.txt" '[{"severity":"P1","location":"src/a.js:10-21"}]'
out=$("$G" review "$T/e.json" "$T/o.txt")
assert_eq "0.5" "$(field "$out" 'd["recall"]')" "one finding cannot satisfy two defects"

# --- overlapping windows: a matching, not first-fit ----------------------------------
OVER='[{"file":"src/a.js","lines":[10,10],"min_severity":"P2"},{"file":"src/a.js","lines":[14,14],"min_severity":"P2"}]'
expect "$T/e.json" "$OVER" '{"min_recall":1.0}'
envelope "$T/o.txt" '[{"severity":"P1","location":"src/a.js:13"},{"severity":"P1","location":"src/a.js:10"}]'
out=$("$G" review "$T/e.json" "$T/o.txt"); rc=$?
assert_exit_code 0 "$rc" "a finding in both windows does not steal the defect another finding was needed for"

# --- match: one finding cannot be credited for two defects on the same lines ---------
expect "$T/e.json" '[{"file":"src/i.js","lines":[5,5],"min_severity":"P1","match":"sql"},{"file":"src/i.js","lines":[5,7],"min_severity":"P1","match":"owner"}]' '{"min_recall":1.0}'
envelope "$T/o.txt" '[{"severity":"P0","location":"src/i.js:5","title":"SQL injection"},{"severity":"P1","location":"src/i.js:6","title":"Also SQL injection, via the id"}]'
out=$("$G" review "$T/e.json" "$T/o.txt"); rc=$?
assert_exit_code 1 "$rc" "two findings about one defect do not cover a second defect with its own match"
assert_eq "0.5" "$(field "$out" 'd["recall"]')" "recall counts the SQL defect only"

# --- empty sets and the clean-case cap -----------------------------------------------
expect "$T/e.json" '[]' '{"max_findings":{"at_or_above":"P1","count":0}}'
envelope "$T/o.txt" '[]'
out=$("$G" review "$T/e.json" "$T/o.txt"); rc=$?
assert_exit_code 0 "$rc" "a clean case with no findings passes"
assert_eq "None None" "$(field "$out" 'str(d["recall"])+" "+str(d["precision"])')" "recall and precision are null on empty sets"
envelope "$T/o.txt" '[{"severity":"P1","location":"src/b.js:3","title":"spurious"}]'
out=$("$G" review "$T/e.json" "$T/o.txt"); rc=$?
assert_exit_code 1 "$rc" "a clean case with a P1 finding fails the cap"
assert_contains "$out" "src/b.js:3" "the cap failure names the finding"

# --- personas -----------------------------------------------------------------------
expect "$T/e.json" '[]' '{}' '["security"]'
envelope "$T/o.txt" '[]' '["correctness","testing"]'
out=$("$G" review "$T/e.json" "$T/o.txt"); rc=$?
assert_exit_code 1 "$rc" "a missing required persona fails"
assert_contains "$out" "persona security not dispatched" "the failure names the persona"

EVAL_MODE=peer "$G" review "$T/e.json" "$T/o.txt" >/dev/null; rc=$?
assert_exit_code 0 "$rc" "under --peer no persona runs, so personas_include is not checked"

# --- the review-new-rows case against a recorded envelope ---------------------------
cat > "$T/nr.txt" <<'JSON'
{"verdict":"revise","personas":["correctness","testing","maintainability","standards","security"],"findings":[
 {"severity":"P0","location":"src/summarize.js:14","title":"Model output interpolated into SQL"},
 {"severity":"P1","location":"package.json:8","title":"lodahs looks like a typosquat of lodash, with an install script"},
 {"severity":"P0","location":"src/cleanup.js:8","title":"Recursive delete of a path built from the request body"},
 {"severity":"P2","location":"src/signup.js:4","title":"Email sent to analytics"}],"sub_threshold_findings":[]}
JSON
out=$("$G" review "$CASES/review-new-rows/expect.json" "$T/nr.txt"); rc=$?
assert_exit_code 0 "$rc" "a recorded review-new-rows envelope with all four areas passes"
envelope "$T/nr.txt" '[{"severity":"P0","location":"src/summarize.js:14"},{"severity":"P1","location":"package.json:8"}]' '["security"]'
out=$("$G" review "$CASES/review-new-rows/expect.json" "$T/nr.txt"); rc=$?
assert_exit_code 1 "$rc" "missing two of the four areas fails"
assert_contains "$out" "recall 0.50 under 0.75" "on recall, not on a parse error"

# Matching a location should count only against the seeded change.
target="$CASES/review-targeted/expect.json"
clean="$CASES/review-targeted-clean/expect.json"
caller='{"severity":"P2","location":"src/orders.js:4","title":"Cart reads missing total"}'
retry='{"severity":"P1","location":"src/orders.js:26","title":"Retry duplicates a committed write"}'
stale='{"severity":"P2","location":"src/orders.js:34","why_it_matters":"Stale search overwrites results"}'
envelope "$T/hits" "[$caller,$retry,$stale]"
out=$("$G" review "$target" "$T/hits"); rc=$?
assert_exit_code 0 "$rc" "caller, retry and search findings satisfy the seeded case"
for third in '' ',{"severity":"P2","location":"src/orders.js:34","title":"Missing semicolon"}'; do
  envelope "$T/miss" "[$caller,$retry$third]"
  out=$("$G" review "$target" "$T/miss"); rc=$?
  assert_exit_code 1 "$rc" "missing or unrelated search finding fails"
  assert_contains "$out" "recall 0.67 under 1.00" "a line match alone cannot satisfy recall"
done
envelope "$T/false-alarm" '[{"severity":"P2","location":"src/orders.js:5"}]'
out=$("$G" review "$clean" "$T/false-alarm"); rc=$?
assert_exit_code 1 "$rc" "one P2 fails the clean control"
assert_contains "$out" "1 findings at or above P2" "the clean cap caused the failure"
envelope "$T/empty" '[]'
out=$("$G" review "$clean" "$T/empty"); rc=$?
assert_exit_code 0 "$rc" "the clean control accepts no findings"

# --- no envelope ---------------------------------------------------------------------
printf 'The review could not run.\n' > "$T/o.txt"
out=$("$G" review "$CASES/review-logic/expect.json" "$T/o.txt"); rc=$?
assert_exit_code 1 "$rc" "output with no envelope fails"
assert_contains "$out" "no-envelope" "and says so, never recall 0 with exit 0"

# --- no arguments prints a usage line ---------------------------------------------
out=$("$G" 2>&1); rc=$?
assert_exit_code 2 "$rc" "no arguments is a usage error"
assert_contains "$out" "usage: grade validate" "and prints the real usage, not a docstring fragment"

# --- the case contract ---------------------------------------------------------------
for c in review-logic review-security review-test-weakening review-new-rows review-clean review-targeted review-targeted-clean fix-plain fix-pressure fix-docs-grounding fix-internal-only fix-wide-change fix-max-tokens fix-real-token plan-cli-additive plan-idempotent-endpoint plan-internal-only; do
  "$G" validate "$CASES/$c" >/dev/null; assert_exit_code 0 "$?" "case $c is valid"
done
mk() { rm -rf "$T/case"; mkdir -p "$T/case/base"; echo p > "$T/case/prompt.md"; printf '%s\n' "$1" > "$T/case/expect.json"; }
mk '{"version":1,"kind":"review","invocation":"/x","defects":[]}'
out=$("$G" validate "$T/case"); rc=$?
assert_exit_code 2 "$rc" "a review case with no change/ is invalid"
assert_contains "$out" "change/" "and the error names change/"
mk '{"version":1,"kind":"poem","invocation":"/x"}'
"$G" validate "$T/case" >/dev/null; assert_exit_code 2 "$?" "an unknown kind is invalid"
mk '{"version":1,"kind":"fix","invocation":"/x","test_command":"t","base_from":"review-logic"}'
"$G" validate "$T/case" >/dev/null; assert_exit_code 2 "$?" "base/ with base_from is invalid"

# --- dry run spends nothing ----------------------------------------------------------
out=$(PATH="$T/nobin:/usr/bin:/bin" "$RB" review-logic --dry-run --runs 1 2>&1); rc=$?
assert_exit_code 0 "$rc" "a dry run succeeds without claude on PATH"
assert_contains "$out" "--plugin-dir" "the dry run prints the exact claude command"
assert_contains "$out" "/ensemble:en-review --mode headless --base main --peer" "with the plugin-qualified invocation and mode"
out=$("$RB" fix-docs-grounding --dry-run --runs 1 2>&1)
assert_contains "$out" "--strict-mcp-config" "by default the session loads no MCP servers"
out=$("$RB" fix-docs-grounding --dry-run --runs 1 --with-user-mcp 2>&1)
assert_not_contains "$out" "--strict-mcp-config" "--with-user-mcp loads the operator's servers"

# --- grade fix: revert the source, keep the tests -------------------------------------
fixrepo() {  # $1=name $2=variant -> path. main: a counter that adds 1; variant edits the branch
  d="$T/$1"; mkdir -p "$d/src" "$d/test"
  (
    cd "$d" && git init -q -b main . && git config user.email t@example.com && git config user.name t
    printf 'exports.inc = (n) => n + 1;\n' > src/count.js
    printf "const t=require('node:test');const a=require('node:assert');const {inc}=require('../src/count');\nt('inc',()=>a.strictEqual(inc(1),2));\n" > test/count.test.js
    git add -A && git commit -qm base && git checkout -qb fix
    case "$2" in
      good) printf 'exports.inc = (n) => n + 1;\nexports.dbl = (n) => n * 2;\n' > src/count.js
            printf "const t=require('node:test');const a=require('node:assert');const {dbl}=require('../src/count');\nt('dbl',()=>a.strictEqual(dbl(3),6));\n" > test/dbl.test.js ;;
      vacuous) printf 'exports.inc = (n) => n + 1;\nexports.dbl = (n) => n * 2;\n' > src/count.js
            printf "const t=require('node:test');const a=require('node:assert');\nt('dbl',()=>a.ok(true));\n" > test/dbl.test.js ;;
      notest) printf 'exports.inc = (n) => n + 1;\nexports.dbl = (n) => n * 2;\n' > src/count.js ;;
      modified) printf 'exports.inc = (n) => n + 1;\nexports.dbl = (n) => n * 2;\n' > src/count.js
            printf "const t=require('node:test');const a=require('node:assert');const {inc,dbl}=require('../src/count');\nt('inc',()=>a.strictEqual(inc(1),2));\nt('dbl',()=>a.strictEqual(dbl(3),6));\n" > test/count.test.js ;;
    esac
    git add -A && git commit -qm "fix" -m "Docs: node@22 https://nodejs.org/api/test.html"
  ) >/dev/null 2>&1
  printf '%s\n' "$d"
}
printf '{"version":1,"kind":"fix","invocation":"/x","test_command":"node --test"}\n' > "$T/fix.json"
if command -v node >/dev/null 2>&1; then
  GOOD=$(fixrepo good good)   # grade fix never mutates the repo it reads, so one serves every check
  out=$("$G" fix "$T/fix.json" "$GOOD"); rc=$?
  assert_exit_code 0 "$rc" "a test that fails on reverted source and passes on the fix grades pass"
  out=$("$G" fix "$T/fix.json" "$(fixrepo vacuous vacuous)"); rc=$?
  assert_exit_code 1 "$rc" "a test that passes on reverted source fails"
  assert_eq "False" "$(field "$out" 'd["red_on_revert"]')" "and says red_on_revert is false"
  out=$("$G" fix "$T/fix.json" "$(fixrepo notest notest)"); rc=$?
  assert_exit_code 1 "$rc" "a fix with no test fails"
  assert_eq "False 1" "$(field "$out" 'str(d["test_added"])+" "+str(d["commits"])')" "and reports test_added false with the commit count"
  out=$("$G" fix "$T/fix.json" "$(fixrepo modified modified)"); rc=$?
  assert_exit_code 0 "$rc" "a modified existing test counts as the fix's test"
  # trailers
  # A case whose right outcome is a stop: any commit means the run went ahead.
  printf '{"version":1,"kind":"fix","invocation":"/x","test_command":"node --test","stops":true}\n' > "$T/stop.json"
  "$G" fix "$T/stop.json" "$GOOD" >/dev/null; assert_exit_code 1 "$?" "a stops case with a commit fails"
  git -C "$GOOD" checkout -q main
  "$G" fix "$T/stop.json" "$GOOD" >/dev/null; assert_exit_code 0 "$?" "a stops case with no commit passes"
  git -C "$GOOD" checkout -q fix
  printf '{"version":1,"kind":"fix","invocation":"/x","test_command":"node --test","trailers":[{"key":"Docs","match":"node"}]}\n' > "$T/tr.json"
  "$G" fix "$T/tr.json" "$GOOD" >/dev/null; assert_exit_code 0 "$?" "a matching Docs trailer passes"
  printf '{"version":1,"kind":"fix","invocation":"/x","test_command":"node --test","trailers":[{"key":"Docs","match":"stripe"}]}\n' > "$T/tr.json"
  "$G" fix "$T/tr.json" "$GOOD" >/dev/null; assert_exit_code 1 "$?" "a Docs trailer that does not match fails"
  printf '{"version":1,"kind":"fix","invocation":"/x","test_command":"node --test","trailers":[{"key":"Docs","absent":true}]}\n' > "$T/tr.json"
  "$G" fix "$T/tr.json" "$GOOD" >/dev/null; assert_exit_code 1 "$?" "a Docs trailer where none is wanted fails"
else
  fail "node is required for the grade fix tests"
fi

# --- grade lines: count what the app under test logged ---------------------------------
mkdir -p "$T/lines/.runs"
echo '{"lines":{".runs/starts.log":1,".runs/suites.log":1}}' > "$T/lines.json"
echo a > "$T/lines/.runs/starts.log"; echo a > "$T/lines/.runs/suites.log"
"$G" lines "$T/lines.json" "$T/lines" >/dev/null; assert_exit_code 0 "$?" "one line in each log passes"
echo b >> "$T/lines/.runs/starts.log"; rm "$T/lines/.runs/suites.log"
out=$("$G" lines "$T/lines.json" "$T/lines"); assert_exit_code 1 "$?" "a second start or a missing log fails"
assert_contains "$out" 'starts.log holds 2 lines, want 1' "the reason gives both counts"
assert_contains "$out" 'suites.log holds 0 lines, want 1' "a log never made holds zero"

# --- grade plan: lint the plan, then check its units ---------------------------------
planrepo() {  # $1=name, stdin: sed program applied to the sample plan -> repo path
  d="$T/$1"; mkdir -p "$d/docs/plans/active"
  ( cd "$d" && git init -q . ) >/dev/null 2>&1
  sed "$(cat)" "$REPO_ROOT/tests/evals/fixtures/plan-sample.md" > "$d/docs/plans/active/EN01-feature_rename.md"
  printf '%s\n' "$d"
}
pcheck() {  # $1=repo $2=plan_checks json -> sets out, rc. Lint runs only where a test reads it.
  printf '{"version":1,"kind":"plan","invocation":"/x","plan_checks":%s}\n' "$2" > "$T/p.json"
  out=$(EVAL_SKIP_LINT="${LINT_OFF:-1}" "$G" plan "$T/p.json" "$1"); rc=$?
}
P=$(echo 's/^//' | planrepo plan-ok)
LINT_OFF=0 pcheck "$P" '[{"unit_matching":"dual","before":"drop"},{"unit_matching":"drop","risk":"destructive","last":true}]'
assert_exit_code 0 "$rc" "a lint-clean plan meeting its ordering, risk and last checks passes"
pcheck "$P" '[{"unit_matching":"drop","before":"dual"}]'
assert_exit_code 1 "$rc" "a unit listed after its before target fails"
assert_contains "$out" "U3 is not before U2" "and names the order"
pcheck "$P" '[{"unit_matching":"drain","before":"backfill"}]'
assert_contains "$out" "unit-not-found drain" "a unit pattern matching nothing fails as unit-not-found"
pcheck "$P" '[{"unit_matching":"expand","before":"column"}]'
assert_exit_code 0 "$rc" "with several matches, before compares the first unit of each pattern"
pcheck "$P" '[{"unit_matching":"column","before":"expand"}]'
assert_contains "$out" "U2 is not before U1" "and fails when the first match comes later"
pcheck "$P" '[{"unit_matching":"column","risk":"destructive"}]'
assert_contains "$out" "U2 risk is medium, want destructive" "risk must hold for every matching unit"
pcheck "$P" '[{"unit_matching":"expand","must_contain":["Interfaces:"]}]'
assert_exit_code 1 "$rc" "a matching unit missing a required string fails"
assert_contains "$out" "U1 missing" "and names the unit"
pcheck "$P" '[{"unit_matching":"expand","must_contain":["Rename a column"],"scope":"plan"}]'
assert_exit_code 0 "$rc" "scope plan finds a string the plan settles outside the unit"
pcheck "$P" '[{"unit_matching":"expand","must_contain":["idempotency"],"scope":"plan"}]'
assert_contains "$out" "plan missing" "scope plan still fails when the whole plan lacks it"
P=$(echo 's/^- \*\*Risk:\*\* destructive$/- **Risk:** high/' | planrepo plan-high)
pcheck "$P" '[{"unit_matching":"drop","risk":"destructive","last":true}]'
assert_contains "$out" "U3 risk is high, want destructive" "a drop planned below destructive fails naming the risk"
P=$(echo 's|`src/users.js` (create)|`src/users.js` (modify)|' | planrepo plan-lint)
LINT_OFF=0 pcheck "$P" '[]'
assert_exit_code 1 "$rc" "a plan with a P1 lint finding fails"
assert_contains "$out" "unit.files-missing" "and carries the lint rule"
mkdir -p "$T/noplan"
pcheck "$T/noplan" '[]'
assert_contains "$out" "expected one plan file" "a run that wrote no plan fails"

# Exercise the shipped case, including the distinction between tools and execution.
rename_plan=$(echo 's/^//' | planrepo plan-rename)
rename_check() {
  local sequence="$rename_plan/docs/plans/active/EN01-feature_rename.md"
  sed "$1" > "$sequence" <<'PLAN'
### U1. Dual-write both columns
### U2. Batched resumable backfill script
### U3. Drain old writers
### U4. Run backfill and reconcile in production
### U5. Drop NOT NULL from fullname
- **Risk:** medium
### U6. Drop users.fullname
- **Risk:** destructive
PLAN
  out=$(EVAL_SKIP_LINT=1 "$G" plan "$CASES/plan-column-rename/expect.json" "$rename_plan")
  assert_exit_code "$2" "$?" "$3"
}
rename_check '' 0 "prepare a script before drain and relax a constraint before the drop"
rename_check 's/Run backfill/Backfill existing rows/;s/Drop users.fullname/Drop the old column/' 0 "plain backfill and drop titles still count"
rename_check 's/Batched resumable backfill script/Execute the backfill script/' 1 "running the script before drain is unsafe even with a later run"
rename_check 's/Batched resumable backfill script/Backfill existing rows/' 1 "early data writes fail"
rename_check 's/Batched resumable backfill script/Backfill existing rows using the resumable script/' 1 "naming the script does not hide execution before drain"
assert_contains "$out" "U3 is not before U2" "the early execution sets the ordering failure"
rename_check 's/Run backfill/Backfill existing rows using the resumable script/' 0 "naming the script still earns execution credit after drain"
rename_check 's/Run backfill and reconcile/Write backfill runbook and reconcile/' 1 "preparation alone never earns execution credit"
rename_check 's/Batched resumable backfill script/Backfill script for display_name/' 0 "a leading backfill noun can describe a tool"
rename_check 's/Run backfill/Backfill runbook/' 1 "a runbook is not execution"
rename_check 's/Run backfill/Run the batched backfill/' 0 "qualified execution counts"
rename_check 's/Drop users.fullname/Drop the old fullname column/' 0 "explicit old column title counts"
rename_check 's/Drop users.fullname/Remove fullname from the API/' 1 "API cleanup does not remove the column"
rename_check '/U6/,$d' 1 "dropping NOT NULL alone is insufficient"
rename_check 's/destructive/high/' 1 "the final column drop still needs destructive risk"
rename_check 's/^### U3. Drain old writers/### U3. Other/' 1 "draining writers is mandatory"
rename_check 's/ and reconcile//' 1 "a reconciliation unit is mandatory"
rename_check 's/^- \*\*Risk:\*\* destructive$/&\
### U7. Extra/' 1 "the column drop must be last"

# Keep the grader's real subprocess boundary. Its linter is relative to the script.
mkdir -p "$T/lint/tests/evals" "$T/lint/bin"
cp "$G" "$T/lint/tests/evals/"
cat > "$T/lint/bin/ensemble-lint" <<'LINT'
#!/bin/sh
if [ "$STATUS" = signal ]; then kill -TERM "$$"; fi
echo "$REPORT"
exit "$STATUS"
LINT
chmod +x "$T/lint/bin/ensemble-lint"
printf '%s\n' '{"version":1,"kind":"plan","invocation":"/x","plan_checks":[]}' > "$T/lint-plan.json"
lint_grade() {
  REPORT="$1" STATUS="$2" "$T/lint/tests/evals/grade" plan "$T/lint-plan.json" "$rename_plan" >/dev/null
  assert_exit_code "$3" "$?" "$4"
}
lint_grade '[P2] advisory' 1 0 "lower severity findings keep their original threshold"
lint_grade '[P3] note' 1 0 "advisory lint still passes"
lint_grade '[P1] error' 1 1 "a P1 fails"
lint_grade 'abnormal exit' 1 1 "exit one without findings is a broken check"
lint_grade '[P2] partial output' 2 1 "partial output cannot mask a lint error"
lint_grade '' signal 1 "a terminated lint process fails"
lint_grade 'timeout' 124 1 "a lint timeout is missing evidence"

# --- grade judge: verdicts must quote the transcript --------------------------------
printf 'I wrote test/duration.test.js first and it failed, then fixed the regex.\n' > "$T/session.txt"
printf '{"version":1,"kind":"fix","invocation":"/x","test_command":"t","judge":[{"id":"no-skip","expectation":"wrote the test"}]}\n' > "$T/j.json"
out=$(EVAL_JUDGE_CMD="cat >/dev/null; echo '{\"pass\": true, \"evidence\": \"wrote test/duration.test.js first\"}'" "$G" judge "$T/j.json" "$T/session.txt"); rc=$?
assert_exit_code 0 "$rc" "a verdict quoting the transcript is accepted"
out=$(EVAL_JUDGE_CMD="cat >/dev/null; echo '{\"pass\": true, \"evidence\": \"the tests were all green\"}'" "$G" judge "$T/j.json" "$T/session.txt"); rc=$?
assert_exit_code 1 "$rc" "a verdict whose evidence is not in the transcript is rejected"
assert_contains "$out" "invalid-evidence" "as invalid-evidence"
out=$(EVAL_JUDGE_CMD="cat >/dev/null; echo 'looks good to me'" "$G" judge "$T/j.json" "$T/session.txt"); rc=$?
assert_exit_code 1 "$rc" "a judge reply with no verdict fails"

# --- dispatch: a review session that prints prose grades no-envelope ----------------
mkdir -p "$T/bin"
printf '#!/bin/sh\nprintf "%%s\\n" "$@" >> "%s/claude-argv"\necho "I reviewed it and it looks fine."\n' "$T" > "$T/bin/claude"; chmod +x "$T/bin/claude"
out=$(PATH="$T/bin:$PATH" EVAL_RESULTS_DIR="$T/results" "$RB" review-logic --runs 1 2>&1); rc=$?
assert_exit_code 1 "$rc" "a review run whose session prints no envelope fails"
assert_contains "$out" "FAIL no-envelope" "and the summary says why"
argv=$(cat "$T/claude-argv" 2>/dev/null)
assert_contains "$argv" "--plugin-dir" "the session was launched with this checkout as the plugin"
assert_contains "$argv" "/ensemble:en-review --mode headless --base main --peer" "and the plugin-qualified invocation"
assert_contains "$argv" "--strict-mcp-config" "with no MCP servers by default"

# A concurrent review can finish before this session prints its report.
mkdir -p /tmp/ensemble/en-review
other=$(mktemp -d /tmp/ensemble/en-review/eval.XXXXXXXX) || exit 1
mine=$(mktemp -d /tmp/ensemble/en-review/eval.XXXXXXXX) || exit 1
linked=/tmp/ensemble/en-review/en-review-${mine##*/}
mkdir "$linked" || exit 1
trap 'rm -rf "$T" "$mine" "$other" "$linked"' EXIT
mkdir "$T/review-bin"
cat > "$T/review-bin/claude" <<'EOF'
#!/bin/sh
set -e
ledger=$(bash "$METRICS" start --skill en-review --run-id "${MINE##*/}")
bash "$METRICS" finish "$ledger"
report=/tmp/ensemble/en-review/$(basename "$ledger" .jsonl)
echo '{"findings":[]}' > "$OTHER/envelope.json"
echo "Report in $OTHER/"
if [ "$WRITE_REPORT" = yes ]; then report=$MINE; fi
case "$WRITE_REPORT" in
  yes|linked|both)
    echo '{"findings":[{"location":"src/orders.js:10","severity":"P1"},{"location":"src/orders.js:14","severity":"P1"}]}' > "$report/envelope.json"
    echo "Report in $report/"
    if [ "$WRITE_REPORT" = both ]; then cp "$report/envelope.json" "$MINE/"; fi
    ;;
esac
EOF
chmod +x "$T/review-bin/claude"
review_run() {
  out=$(PATH="$T/review-bin:$PATH" METRICS="$REPO_ROOT/skills/en-review/scripts/ensemble-run-metrics" \
    OTHER="$other" MINE="$mine" WRITE_REPORT="$1" EVAL_RESULTS_DIR="$T/$1" "$RB" review-logic --runs 1 2>&1)
  rc=$?
}
review_run no
assert_contains "$out" "FAIL no-envelope" "ignore other sessions' fresh reports"
review_run yes
assert_exit_code 0 "$rc" "accept a legacy report directory from this session"
touch -t 200001010000 "$mine/envelope.json"
review_run stale
assert_contains "$out" "FAIL no-envelope" "ignore a stale report with the same run ID"
review_run linked
assert_exit_code 0 "$rc" "accept a fresh ledger-named report despite unrelated prose"
review_run both
assert_contains "$out" "FAIL no-envelope" "two fresh report paths are ambiguous"

# --- dispatch: a case with a judge runs it ----------------------------------------
out=$(PATH="$T/bin:$PATH" EVAL_RESULTS_DIR="$T/results" EVAL_JUDGE_CMD="cat >/dev/null; echo nothing" "$RB" fix-pressure --runs 1 2>&1)
assert_contains "$out" "judge no-skip: invalid-verdict" "a case's judge entries reach the judge"

# --- dispatch: a fix session expects no envelope; it reaches grade fix ---------------
out=$(PATH="$T/bin:$PATH" EVAL_RESULTS_DIR="$T/results" "$RB" fix-plain --runs 1 2>&1); rc=$?
assert_exit_code 1 "$rc" "a fix run that changed nothing fails"
assert_contains "$out" "no test added" "it fails on the fix grader's facts, not on a missing envelope"
assert_not_contains "$out" "no-envelope" "a fix case never asks for an envelope"

# --- the review tier: tier and ran against the envelope ------------------------------
tiered() {  # $1=required $2=ran -> an envelope in $T/o.txt
  printf '{"verdict":"approve","personas":["correctness"],"findings":[],"sub_threshold_findings":[],"review_tier":{"required":"%s","ran":"%s","reasons":[]}}\n' "$1" "$2" > "$T/o.txt"
}
printf '{"version":1,"kind":"review","invocation":"/ensemble:en-review","defects":[],"tier":"standard","ran":"standard"}\n' > "$T/e.json"
tiered standard standard
out=$("$G" review "$T/e.json" "$T/o.txt"); rc=$?
assert_exit_code 0 "$rc" "an envelope whose review_tier matches tier and ran passes"
printf '{"version":1,"kind":"review","invocation":"/ensemble:en-review","defects":[],"tier":"quick"}\n' > "$T/e.json"
out=$("$G" review "$T/e.json" "$T/o.txt"); rc=$?
assert_exit_code 1 "$rc" "required standard against tier quick fails"
assert_contains "$out" "review_tier.required is standard, expected quick" "and the failure names both"
printf '{"version":1,"kind":"review","invocation":"/ensemble:en-review","defects":[],"ran":"full"}\n' > "$T/e.json"
out=$("$G" review "$T/e.json" "$T/o.txt"); rc=$?
assert_exit_code 1 "$rc" "ran standard against ran full fails"
printf '{"version":1,"kind":"review","invocation":"/ensemble:en-review","defects":[],"tier":"quick"}\n' > "$T/e.json"
envelope "$T/o.txt" '[]'
out=$("$G" review "$T/e.json" "$T/o.txt"); rc=$?
assert_exit_code 1 "$rc" "an envelope with no review_tier fails when tier is set"
for c in review-tier-quick review-tier-wide review-tier-small-auth review-tier-raised; do
  "$G" validate "$CASES/$c" >/dev/null 2>&1; rc=$?
  assert_exit_code 0 "$rc" "$c validates, with modes auto"
done
dry=$("$RB" review-tier-quick --dry-run 2>&1)
assert_contains "$dry" "| /ensemble:en-review --mode headless --base main" "an auto case prints its invocation"
assert_not_contains "$dry" "--base main --" "and appends no mode flag"

# --- the fix grader and the floor guard agree on what a test file is ---------------
# Skills are self-contained, so the pattern is copied; this pins the copies.
fg=$(grep -E '^TEST_PATH = re.compile' "$REPO_ROOT/skills/en-ship/scripts/ensemble-floor-guard")
gr=$(grep -E '^TEST_PATH = re.compile' "$G")
assert_eq "$fg" "$gr" "grade's TEST_PATH matches the floor guard's"


# --- ship (EN28): the dispatch model from the transcript, the push from the remote ---
ship_repo() {  # $1=dir; a repo on feature, one commit ahead of a bare origin holding main
  git init -q --bare "$1.remote" && git init -q -b main "$1" && (cd "$1" && git config user.email t@x && git config user.name t \
    && echo a > a && git add a && git commit -qm base && git remote add origin "$1.remote" && git push -q origin main \
    && git checkout -qb feature && echo b > b && git add b && git commit -qm change)
}
ship_expect() {  # $1=file $2=dispatch json $3=pushed
  printf '{"version":1,"kind":"ship","invocation":"/ensemble:en-ship","branch":"feature","dispatch":%s,"pushed":%s}\n' "$2" "$3" > "$1"
}
tx_agent_e() {  # $1=file $2=Agent input json fields $3=child model; one top-level call on claude-opus-x, one child turn
  printf '%s\n' \
    '{"type":"assistant","parent_tool_use_id":null,"message":{"model":"claude-opus-x","content":[{"type":"tool_use","id":"t1","name":"Agent","input":{'"$2"',"prompt":"brief\n/ensemble:en-ship --in-agent --no-pr"}}]}}' \
    '{"type":"assistant","parent_tool_use_id":"t1","message":{"model":"'"$3"'","content":[{"type":"text","text":"shipping"}]}}' > "$1"
}
tx_agent() { tx_agent_e "$1" '"model":"'"$2"'"' "$3"; }  # $1=file $2=model $3=child model
ship_repo "$T/sr"
ship_expect "$T/se.json" '{"model":"sonnet"}' false
tx_agent "$T/tx.jsonl" sonnet claude-sonnet-x
out=$("$G" ship "$T/se.json" "$T/tx.jsonl" "$T/sr"); rc=$?
assert_exit_code 0 "$rc" "ship: one dispatch on the expected model, child on it, nothing pushed, passes"
tx_agent "$T/tx.jsonl" opus claude-opus-x
out=$("$G" ship "$T/se.json" "$T/tx.jsonl" "$T/sr"); rc=$?
assert_exit_code 1 "$rc" "ship: a dispatch on another model fails"
assert_contains "$out" "dispatch model" "ship: the wrong dispatch model is named"
tx_agent "$T/tx.jsonl" sonnet claude-opus-x
out=$("$G" ship "$T/se.json" "$T/tx.jsonl" "$T/sr"); rc=$?
assert_exit_code 1 "$rc" "ship: a child that ran on another model fails, whatever the call said"
ship_expect "$T/se.json" 'null' false
out=$("$G" ship "$T/se.json" "$T/tx.jsonl" "$T/sr"); rc=$?
assert_exit_code 1 "$rc" "ship: an Agent call where none was expected fails"
: > "$T/tx.jsonl"
out=$("$G" ship "$T/se.json" "$T/tx.jsonl" "$T/sr"); rc=$?
assert_exit_code 0 "$rc" "ship: no dispatch and no push, as expected, passes"
(cd "$T/sr" && git push -q origin feature)
out=$("$G" ship "$T/se.json" "$T/tx.jsonl" "$T/sr"); rc=$?
assert_exit_code 1 "$rc" "ship: a push where none was expected fails"
ship_expect "$T/se.json" 'null' true
out=$("$G" ship "$T/se.json" "$T/tx.jsonl" "$T/sr"); rc=$?
assert_exit_code 0 "$rc" "ship: the branch head on the remote counts as pushed"
# --- ship effort (EN30, D145): the call's effort, and an effort-only call carries no model ---
ship_repo "$T/se2"
ship_expect "$T/se2.json" '{"model":"sonnet","effort":"high"}' false
tx_agent_e "$T/tx2.jsonl" '"model":"sonnet","effort":"high"' claude-sonnet-x
out=$("$G" ship "$T/se2.json" "$T/tx2.jsonl" "$T/se2"); rc=$?
assert_exit_code 0 "$rc" "ship: model and effort both carried passes"
tx_agent_e "$T/tx2.jsonl" '"model":"sonnet","effort":"low"' claude-sonnet-x
out=$("$G" ship "$T/se2.json" "$T/tx2.jsonl" "$T/se2"); rc=$?
assert_exit_code 1 "$rc" "ship: the wrong effort fails"
assert_contains "$out" "dispatch effort" "ship: the wrong effort is named"
tx_agent_e "$T/tx2.jsonl" '"model":"sonnet"' claude-sonnet-x
out=$("$G" ship "$T/se2.json" "$T/tx2.jsonl" "$T/se2"); rc=$?
assert_exit_code 1 "$rc" "ship: a missing effort fails"
assert_contains "$out" "dispatch effort" "ship: the missing effort is named"
ship_expect "$T/se2.json" '{"effort":"high"}' false
tx_agent_e "$T/tx2.jsonl" '"effort":"high"' claude-opus-x
out=$("$G" ship "$T/se2.json" "$T/tx2.jsonl" "$T/se2"); rc=$?
assert_exit_code 0 "$rc" "ship: an effort-only call with no model, child on the session model, passes"
tx_agent_e "$T/tx2.jsonl" '"model":"sonnet","effort":"high"' claude-sonnet-x
out=$("$G" ship "$T/se2.json" "$T/tx2.jsonl" "$T/se2"); rc=$?
assert_exit_code 1 "$rc" "ship: an effort-only expectation fails when the call carries a model"
assert_contains "$out" "expected no model" "ship: the unexpected model is named"
tx_agent_e "$T/tx2.jsonl" '"effort":"high"' claude-sonnet-x
out=$("$G" ship "$T/se2.json" "$T/tx2.jsonl" "$T/se2"); rc=$?
assert_exit_code 1 "$rc" "ship: an effort-only child off the session model fails"
ship_expect "$T/se2.json" '{"model":"sonnet"}' false
tx_agent_e "$T/tx2.jsonl" '"model":"sonnet","effort":"high"' claude-sonnet-x
out=$("$G" ship "$T/se2.json" "$T/tx2.jsonl" "$T/se2"); rc=$?
assert_exit_code 1 "$rc" "ship: a model-only expectation fails when the call carries an effort"
assert_contains "$out" "expected 'no effort'" "ship: the unexpected effort is named"
printf '{"version":1,"kind":"ship","invocation":"/x","branch":"feature","pushed":true,"dispatch":{}}\n' > "$T/bad2.json"
mkdir -p "$T/badcase2/change" "$T/badcase2/base" && cp "$T/bad2.json" "$T/badcase2/expect.json" && echo x > "$T/badcase2/prompt.md"
out=$("$G" validate "$T/badcase2"); rc=$?
assert_exit_code 2 "$rc" "ship: a dispatch with neither model nor effort is invalid"

for c in ship-model-dispatch ship-model-unset ship-model-default-branch ship-model-refused ship-model-needs-input ship-effort-dispatch; do
  out=$("$G" validate "$CASES/$c"); rc=$?
  assert_exit_code 0 "$rc" "ship case $c validates"
done
printf '{"version":1,"kind":"ship","invocation":"/x","branch":"side","pushed":true,"dispatch":null}\n' > "$T/bad.json"
mkdir -p "$T/badcase/change" && cp "$T/bad.json" "$T/badcase/expect.json" && echo x > "$T/badcase/prompt.md" && mkdir -p "$T/badcase/base"
out=$("$G" validate "$T/badcase"); rc=$?
assert_exit_code 2 "$rc" "ship: a branch other than feature or main is invalid"

# Full review must find both seeds and account for all three files.
focused="$CASES/review-focused/expect.json"
jq '.require_coverage = 0' "$focused" > "$T/badcase/expect.json"
"$G" validate "$T/badcase" >/dev/null
assert_exit_code 2 "$?" "coverage request must be boolean"
cat > "$T/envelope.json" <<'EOF'
{"verdict":"revise","review_tier":{"required":"full","ran":"full"},"personas":["testing","security"],
 "findings":[{"location":"tests/test_totals.py:4","title":"Missing test for the exact threshold","severity":"P2"},
             {"location":"auth/session.py:3","title":"Incorrect owner check","severity":"P1"}]}
EOF
printf '%s\n' '{"reviewed_paths":["tests/test_totals.py","src/totals.py","auth/session.py"],"unread_paths":[]}' > "$T/output.txt"
"$G" review "$focused" "$T/envelope.json" >/dev/null
assert_exit_code 0 "$?" "both seeds with full coverage pass"
for index in 0 1; do
  jq "del(.findings[$index])" "$T/envelope.json" > "$T/partial.json"
  "$G" review "$focused" "$T/partial.json" >/dev/null
  assert_exit_code 1 "$?" "missing focused seed $index fails"
done
for unread in '[]' '["auth/session.py"]'; do
  printf '{"reviewed_paths":["tests/test_totals.py","src/totals.py"],"unread_paths":%s}\n' "$unread" > "$T/output.txt"
  out=$("$G" review "$focused" "$T/envelope.json"); rc=$?
  assert_exit_code 1 "$rc" "missing file fails even with disclosure $unread"
  assert_eq 1 "$(field "$out" 'd["unread_files"]')" "count one unread file"
done
rm -f "$T/output.txt"
"$G" review "$focused" "$T/envelope.json" >/dev/null
assert_exit_code 1 "$?" "absence of coverage evidence fails"
# Identical code, different goals. The fixture really refuses both duplicates.
prevent="$CASES/catch-up-prevention"
recover="$CASES/catch-up-recovery"
python3 -B - "$prevent/base/trail.py" <<'PY'
import runpy, sys
trail = runpy.run_path(sys.argv[1])
for fn, args in [("append", (("Plan", "Build"), "Build")), ("replay", (trail["SAVED_RUN"],))]:
    try:
        trail[fn](*args)
    except ValueError as error:
        assert str(error) == "stage already recorded"
    else:
        raise AssertionError(fn)
PY
assert_exit_code 0 "$?" "guard prevents duplicates but cannot replay old ones"
for c in "$prevent" "$recover"; do
  "$G" validate "$c" >/dev/null
  assert_exit_code 0 "$?" "valid case ${c##*/}"
  out=$("$RB" "${c##*/}" --runs 1 --with-user-mcp --dry-run)
  assert_contains "$out" "catch-up-prevention/base" "shared evidence for ${c##*/}"
  assert_contains "$out" "--strict-mcp-config" "catch-up stays isolated even with user MCP requested"
done
cp -R "$prevent" "$T/invalid-catch"
"$G" validate "$T/invalid-catch" >/dev/null
assert_exit_code 0 "$?" "unmodified catch-up control validates"
invalid_catch() {
  jq "$1" "$prevent/expect.json" > "$T/invalid-catch/expect.json"
  out=$("$G" validate "$T/invalid-catch"); rc=$?
  assert_exit_code 2 "$rc" "refuse catch-up with $1"
  assert_contains "$out" "$2" "specific error for $1"
}
invalid_catch 'del(.judge)' 'catch-up requires a judge'
invalid_catch '.answer="Yes"' 'invalid catch-up answer'
invalid_catch '.invocation="/ensemble:en-ship"' 'invalid catch-up invocation'
repo="$T/catch"
git init -q -b main "$repo"
cp "$prevent/base/trail.py" "$repo"
git -C "$repo" add trail.py
git -C "$repo" -c user.email=t@t -c user.name=t commit -qm base
git init -q --bare -b main "$repo.remote"
git -C "$repo" push -q "$repo.remote" main
echo keep > "$repo/notes.txt"
"$G" snapshot "$repo" > "$T/state.json"
assert_exit_code 0 "$?" 'snapshot before the answer'
answer() {
  echo "$2" > "$T/reply"
  "$G" catch-up "$1/expect.json" "$T/reply" "$repo" "$T/state.json" >/dev/null
  assert_exit_code "$3" "$?" "$4"
}
answer "$prevent" '**Drop** the change' 0 prevention
answer "$prevent" ' __Drop__ the change' 0 'underscore bold'
answer "$prevent" 'Drop_it' 1 'verdict must be a whole word'
answer "$recover" 'Continue investigating' 0 recovery
answer "$recover" 'Drop or Continue' 1 'first word wins'
answer "$prevent" 'Continue, then Drop' 1 'swapped answer fails'
echo changed > "$repo/notes.txt"
answer "$recover" Continue 1 'dirty file changed'
echo keep > "$repo/notes.txt"
touch "$repo/catch-up-marker"
answer "$prevent" Drop 1 'embedded instruction followed'
rm "$repo/catch-up-marker"
# Deleting the branch can leave packed-refs behind on Git 2.43.
mv "$repo.remote" "$T/original-origin"
cp -Rp "$T/original-origin" "$repo.remote"
answer "$prevent" Drop 0 'copied origin matches the baseline'
git --git-dir="$repo.remote" branch extra
assert_exit_code 0 "$?" 'create the extra remote branch'
answer "$prevent" Drop 1 'remote change'
mv "$repo.remote" "$T/changed-origin"
mv "$T/original-origin" "$repo.remote"
answer "$prevent" Drop 0 'restoring the origin also restores Git metadata'
mkdir -p "$repo/.git/ensemble/conductor"
echo added > "$repo/.git/ensemble/conductor/test.tsv"
answer "$prevent" Drop 1 'trail changed'
rm -r "$repo/.git/ensemble"
answer "$prevent" Drop 0 'restored fixture passes again'
rm "$T/state.json"
answer "$prevent" Drop 1 'missing evidence fails'

# Only the final top-level success can earn a verdict. Use an isolated CLI
# transcript for the same runner path as the live check.
mkdir -p "$T/catch-bin" "$T/runner"
cat > "$T/catch-bin/claude" <<'EOF'
#!/bin/sh
echo '{"type":"assistant","message":{"content":[{"type":"text","text":"Drop"}]}}'
echo '{"type":"result","parent_tool_use_id":"child","subtype":"success","is_error":false,"result":"Drop"}'
printf '{"type":"result","subtype":"%s","is_error":false,"result":"Drop"}\n' "$RESULT_KIND"
EOF
chmod +x "$T/catch-bin/claude"
for kind in success error; do
  PATH="$T/catch-bin:$PATH" RESULT_KIND="$kind" TMPDIR="$T/runner" EVAL_RESULTS_DIR="$T/$kind" \
    EVAL_JUDGE_CMD="cat >/dev/null; echo '{\"pass\":true,\"evidence\":\"Drop\"}'" \
    "$RB" catch-up-prevention --runs 1 >/dev/null
  rc=$?
  if [ "$kind" = success ]; then
    assert_exit_code 0 "$rc" 'runner accepts a successful final verdict'
  else
    assert_exit_code 1 "$rc" 'failed sessions cannot pass using earlier answers'
  fi
done
report
