#!/usr/bin/env bash
# Tests for skills/en-conductor/scripts/ensemble-conductor-trail (EN27 U4).
#
# Runs the script in throwaway git repos and reads the trail back as the skill's
# resume does. Nothing here touches the Ensemble checkout.

set -u
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
. "$REPO_ROOT/tests/lib/assert.sh"
. "$SCRIPT_DIR/qa-fixture.sh"
TEST_NAME="conductor trail"

T="$REPO_ROOT/skills/en-conductor/scripts/ensemble-conductor-trail"
SCRATCH=$(mktemp -d)
trap 'rm -rf "$SCRATCH"' EXIT

fresh_repo() {
  local d="$SCRATCH/$1"
  mkdir -p "$d"
  git -C "$d" init -q
  git -C "$d" -c user.name=t -c user.email=t@t commit -q --allow-empty -m init
  printf '%s' "$d"
}
start_run() { bash "$T" start --request "$1" --route fix --done-when "PR open"; }
rc_of() { "$@" >/dev/null 2>&1; echo $?; }

# --- finish records the run on the rollup, without the free text ---------------
M="$REPO_ROOT/skills/en-conductor/scripts/ensemble-run-metrics"
open_run() { # <repo>: a run the way the skill opens it
  ( cd "$1" && bash "$T" start --metrics-ledger "$(bash "$M" start --skill en-conductor)" \
      --request 'do-not-store-this-request' --route fix --done-when 'PR open' >/dev/null )
}
rollup() { # <analytics-dir> <skill>: that skill's line
  cat "$1"/*.jsonl 2>/dev/null | jq -c --arg s "$2" 'select(.skill == $s)'
}
close_run() { # finish, then close whatever it names, as the skill does
  local ledger; ledger=$(bash "$T" finish "$@") && [ -z "$ledger" ] || bash "$M" finish "$ledger" >/dev/null 2>&1
}

metrics_repo=$(fresh_repo metrics)
AN="$SCRATCH/analytics"
(
  cd "$metrics_repo" || exit 1
  export ENSEMBLE_ANALYTICS_DIR="$AN"
  unset ENSEMBLE_RUN_LEDGER ENSEMBLE_METRICS
  open_run "$metrics_repo"
  bash "$T" log decision route options 'none' >/dev/null
  bash "$T" log decision route local_only 'true' >/dev/null
  bash "$T" log question fix 'q?' 'a' >/dev/null
  bash "$T" log decision fix redispatch 'q?: a' >/dev/null
  bash "$T" log decision route plan 'risk surface' >/dev/null
  bash "$T" log stage fix skipped 'en-fix: needs-plan clean risk surface' >/dev/null
  path=$(bash "$T" latest)
  bash "$T" log decision plan started "$(basename "$path" .tsv)"
  bash "$T" log decision plan peer 'accepted' >/dev/null
  bash "$T" log stage plan ok 'plan.md' >/dev/null
  bash "$T" log decision build redispatch 'gate_required: U2' >/dev/null
  bash "$T" log stage build ok 'audited' >/dev/null
  bash "$T" log stage qa failed 'cart' >/dev/null
  bash "$T" log decision qa started "$(basename "$path" .tsv)"
  qa_required
  qa_check pass --page "$qa_page"
  bash "$T" log stage qa ok "$qa_summary" >/dev/null
  close_run stopped ship 'do-not-store-this-reason'
)
ROLL=$(rollup "$AN" en-conductor)
c() { printf '%s' "$ROLL" | jq -r ".detail.conductor$1"; }
assert_eq "plan"    "$(c .route)"        "a reroute to plan wins over the start row"
assert_eq "stopped" "$(c .state)"        "the final state is recorded"
assert_eq "ship"    "$(c .stage)"        "the stage it ended at is recorded"
assert_eq "ok"      "$(c .stages.plan)"  "each stage's result is recorded"
assert_eq "ok"      "$(c .stages.qa)"    "a stage's last row wins"
assert_eq "1"       "$(c .questions)"    "questions are counted"
assert_eq "1"       "$(c .redispatches)" "fix redispatches are counted, a build redispatch is not"
assert_eq "4"       "$(c .decisions)"    "real decisions exclude route and dispatch bookkeeping"
case "$ROLL" in
  *do-not-store*) fail "the rollup must not hold the request or the reason" "$ROLL" ;;
  *) pass "the rollup holds neither the request nor the reason" ;;
esac

plain_repo=$(fresh_repo metrics-plain)
(
  cd "$plain_repo" || exit 1
  export ENSEMBLE_ANALYTICS_DIR="$SCRATCH/plain-analytics"
  unset ENSEMBLE_RUN_LEDGER ENSEMBLE_METRICS
  open_run "$plain_repo"
  bash "$T" log decision route options 'none' >/dev/null
  close_run done fix 'ok'
)
ROLL=$(rollup "$SCRATCH/plain-analytics" en-conductor)
assert_eq "fix"  "$(c .route)" "with no reroute the start route stands"
assert_eq "done" "$(c .state)" "a finished run records done"
assert_eq "false" "$(c ' | has("fix_outcome")')" "no fix stage row, no fix_outcome"
assert_eq "false" "$(c ' | has("redispatches")')" "no fix stage row, no redispatches"

# The Fix stage logs the en-fix: line as its evidence, so the rollup can tell
# shipped from ready from a reroute. The word is checked against the contract's
# seven lines, because the payload is built without escaping.
fix_repo=$(fresh_repo metrics-fix)
(
  cd "$fix_repo" || exit 1
  export ENSEMBLE_ANALYTICS_DIR="$SCRATCH/fix-analytics"
  unset ENSEMBLE_RUN_LEDGER ENSEMBLE_METRICS
  open_run "$fix_repo"
  bash "$T" log decision route options 'none' >/dev/null
  bash "$T" log decision fix redispatch 'which message?: the short one' >/dev/null
  bash "$T" log decision fix redispatch 'which default?: zero' >/dev/null
  bash "$T" log stage fix ok 'en-fix: shipped https://example.test/pull/1 clean' >/dev/null
  close_run done fix 'PR open'
)
ROLL=$(rollup "$SCRATCH/fix-analytics" en-conductor)
assert_eq "shipped" "$(c .fix_outcome)"  "the en-fix: word is recorded"
assert_eq "2"       "$(c .redispatches)" "each fix redispatch is counted"
case "$ROLL" in
  *example.test*) fail "the rollup must not hold the PR url" "$ROLL" ;;
  *) pass "the rollup holds only the outcome word" ;;
esac

fix_outcome_of() { # <case> <evidence>: the fix_outcome a run with that Fix row records
  local d; d=$(fresh_repo "metrics-word-$1")
  (
    cd "$d" || exit 1
    export ENSEMBLE_ANALYTICS_DIR="$SCRATCH/word-$1"
    unset ENSEMBLE_RUN_LEDGER ENSEMBLE_METRICS
    open_run "$d"
    bash "$T" log stage fix failed "$2" >/dev/null
    close_run stopped fix 'r'
  )
  ROLL=$(rollup "$SCRATCH/word-$1" en-conductor)
  [ -n "$ROLL" ] || { printf 'no-valid-rollup'; return; }
  c .fix_outcome
}
while IFS='|' read -r name evidence want; do
  assert_eq "$want" "$(fix_outcome_of "$name" "$evidence")" "evidence '$evidence' records $want"
done <<'CASES'
shipped|en-fix: shipped https://example.test/pull/1 clean|shipped
ready|en-fix: ready fix-x|ready
plan-clean|en-fix: needs-plan clean touches auth|needs-plan
plan-edited|en-fix: needs-plan edited a migration|needs-plan
decision|en-fix: needs-decision which message?|needs-decision
split|en-fix: split a; b|split
stopped|en-fix: stopped P0 in review|stopped
glued|en-fix: shipped2 x|unknown
foreign|en-fix: bogus x|unknown
quote|en-fix: shipped"},{"x":"y|unknown
prose|agent returned prose, no contract line|unknown
CASES
ROLL=$(rollup "$SCRATCH/word-prose" en-conductor)
assert_eq "0" "$(c .redispatches)" "no redispatch rows count zero"

# A stage agent that dies leaves its run open, and it is then the newest open run.
# The conductor's event and close must still land on the conductor's own run.
child_repo=$(fresh_repo metrics-child)
(
  cd "$child_repo" || exit 1
  export ENSEMBLE_ANALYTICS_DIR="$SCRATCH/child"
  unset ENSEMBLE_RUN_LEDGER ENSEMBLE_METRICS
  open_run "$child_repo"
  bash "$M" start --skill en-build >/dev/null 2>&1
  close_run stopped build 'stage agent died'
)
ROLL=$(rollup "$SCRATCH/child" en-conductor)
assert_eq "stopped" "$(c .state)" "a child left open does not take the conductor's event or close"
# The stage is over once the conductor closes, so its run closes with it and keeps
# its own rollup line, rather than parenting every later run in the repo.
child_roll=$(rollup "$SCRATCH/child" en-build)
[ -n "$child_roll" ] \
  && pass "the conductor's close also closes a stage left open" \
  || fail "the conductor's close must close a stage left open"
assert_eq "$(printf '%s' "$ROLL" | jq -r .run_id)" "$(printf '%s' "$child_roll" | jq -r .parent_run_id)" \
  "the abandoned stage still links to the conductor"

# A stage that stops with its run open must not become the next stage's parent.
# The conductor logs a row only once the stage has returned, so that is the moment
# the stale run closes. en-plan's draft stop and en-build's gate returns do this.
stale_repo=$(fresh_repo metrics-stale)
stale_out=$(
  cd "$stale_repo" || exit 1
  export ENSEMBLE_ANALYTICS_DIR="$SCRATCH/stale"
  unset ENSEMBLE_RUN_LEDGER ENSEMBLE_METRICS
  open_run "$stale_repo"
  bash "$M" start --skill en-plan >/dev/null 2>&1
  bash "$T" log stage plan failed 'draft stop' >/dev/null
  next=$(bash "$M" start --skill en-build 2>/dev/null)
  jq -r .parent_run_id "$next" | head -1
  bash "$M" finish "$next" >/dev/null 2>&1
  close_run stopped build 'gate'
)
ROLL=$(rollup "$SCRATCH/stale" en-conductor)
assert_eq "$(printf '%s' "$ROLL" | jq -r .run_id)" "$stale_out" \
  "a stage dispatched after a stop parents to the conductor, not the stale run"
assert_eq "$(printf '%s' "$ROLL" | jq -r .run_id)" "$(rollup "$SCRATCH/stale" en-plan | jq -r .parent_run_id)" \
  "the stopped stage gets its own rollup line under the conductor"

# Plan and an in-session Build run while the conductor logs questions, so those
# rows must leave the stage open. A close there would make the stage's own pathless
# `finish` close the conductor, and the rollup would lose the conductor's detail.
live_repo=$(fresh_repo metrics-live)
(
  cd "$live_repo" || exit 1
  export ENSEMBLE_ANALYTICS_DIR="$SCRATCH/live"
  unset ENSEMBLE_RUN_LEDGER ENSEMBLE_METRICS
  open_run "$live_repo"
  child=$(bash "$M" start --skill en-plan 2>/dev/null)
  bash "$T" log question plan 'q?' 'a' >/dev/null
  bash "$T" log decision plan peer 'accepted' >/dev/null
  cp "$child" "$SCRATCH/live-child-copy"
  bash "$M" finish >/dev/null 2>&1
  bash "$T" log stage plan ok 'plan.md' >/dev/null
  close_run done plan 'ok'
)
grep -q '"kind":"finish"' "$SCRATCH/live-child-copy" \
  && fail "a question or decision row leaves a running stage open" \
  || pass "a question or decision row leaves a running stage open"
ROLL=$(rollup "$SCRATCH/live" en-conductor)
assert_eq "done" "$(c .state)" "the stage's own finish leaves the conductor's run for the conductor"

# A fallback reruns the stage straight after this row, with no stage row between.
fb_repo=$(fresh_repo metrics-fallback)
fb_parent=$(
  cd "$fb_repo" || exit 1
  export ENSEMBLE_ANALYTICS_DIR="$SCRATCH/fallback"
  unset ENSEMBLE_RUN_LEDGER ENSEMBLE_METRICS
  open_run "$fb_repo"
  bash "$M" start --skill en-qa >/dev/null 2>&1
  bash "$T" log decision qa fallback 'agent returned nothing' >/dev/null
  rerun=$(bash "$M" start --skill en-qa 2>/dev/null)
  jq -r .parent_run_id "$rerun" | head -1
  bash "$M" finish "$rerun" >/dev/null 2>&1
  close_run done qa 'ok'
)
ROLL=$(rollup "$SCRATCH/fallback" en-conductor)
assert_eq "$(printf '%s' "$ROLL" | jq -r .run_id)" "$fb_parent" "a fallback rerun parents to the conductor, not the dead agent"

# A needs-decision redispatch and a needs-plan reroute each start the next stage
# straight after their row, with no stage row between, so each row closes a Fix
# agent that returned with its run open.
arm_case() { # <stage> <key> <value>
  local arm_repo arm_parent
  arm_repo=$(fresh_repo "metrics-$1-$2")
  arm_parent=$(
    cd "$arm_repo" || exit 1
    export ENSEMBLE_ANALYTICS_DIR="$SCRATCH/arm-$2"
    unset ENSEMBLE_RUN_LEDGER ENSEMBLE_METRICS
    open_run "$arm_repo"
    bash "$M" start --skill en-fix >/dev/null 2>&1
    bash "$T" log decision "$1" "$2" "$3" >/dev/null
    next=$(bash "$M" start --skill en-plan 2>/dev/null)
    jq -r .parent_run_id "$next" | head -1
    bash "$M" finish "$next" >/dev/null 2>&1
    close_run done plan 'ok'
  )
  ROLL=$(rollup "$SCRATCH/arm-$2" en-conductor)
  assert_eq "$(printf '%s' "$ROLL" | jq -r .run_id)" "$arm_parent" \
    "a decision $1 $2 row closes the Fix agent's run before the next stage starts"
}
arm_case fix redispatch 'q?: a'
arm_case route plan 'risk surface'

# A resumed run is its own rollup line, so it reports only what it did.
resume_repo=$(fresh_repo metrics-resume)
(
  cd "$resume_repo" || exit 1
  export ENSEMBLE_ANALYTICS_DIR="$SCRATCH/resume"
  unset ENSEMBLE_RUN_LEDGER ENSEMBLE_METRICS
  open_run "$resume_repo"
  bash "$T" log question plan 'q?' 'a' >/dev/null
  bash "$T" log decision fix redispatch 'q?: a' >/dev/null
  bash "$T" log stage fix skipped 'en-fix: needs-plan clean risk' >/dev/null
  bash "$T" log stage plan ok 'plan.md' >/dev/null
  close_run stopped build 'first stop'
  bash "$T" resume --metrics-ledger "$(bash "$M" start --skill en-conductor)" >/dev/null
  bash "$T" log stage ship ok 'pr' >/dev/null
  close_run done ship 'ok'
)
ROLL=$(rollup "$SCRATCH/resume" en-conductor | tail -n 1)
assert_eq "done" "$(c .state)"       "the resumed run has its own rollup line"
assert_eq "null" "$(c .stages.plan)" "it does not claim the stages before the resume"
assert_eq "ok"   "$(c .stages.ship)" "it records its own stages"
assert_eq "0"    "$(c .questions)"   "and only its own questions"
assert_eq "false" "$(c ' | has("fix_outcome")')" "nor the Fix outcome logged before the resume"

gone_repo=$(fresh_repo metrics-gone)
(
  cd "$gone_repo" || exit 1
  export ENSEMBLE_ANALYTICS_DIR="$SCRATCH/gone"
  unset ENSEMBLE_RUN_LEDGER ENSEMBLE_METRICS
  bash "$T" start --metrics-ledger "$SCRATCH/no-such-ledger.jsonl" --request 'r' --route fix --done-when 'PR open' >/dev/null
  bash "$T" finish done fix 'ok' >/dev/null 2>&1
) && pass "a missing ledger does not fail finish" || fail "a missing ledger must not fail finish"

off_repo=$(fresh_repo metrics-off)
(
  cd "$off_repo" || exit 1
  export ENSEMBLE_ANALYTICS_DIR="$SCRATCH/off" ENSEMBLE_METRICS=off
  bash "$T" start --metrics-ledger "$(bash "$M" start --skill en-conductor)" --request 'r' --route fix --done-when 'PR open' >/dev/null
  [ -z "$(bash "$T" finish done fix 'ok')" ]
) && pass "finish still succeeds with metrics off, and names no ledger" || fail "metrics off must not fail finish"
[ ! -e "$SCRATCH/off" ] && pass "metrics off writes nothing" || fail "metrics off must write nothing"

# --- a whole run ---
R=$(fresh_repo whole); cd "$R" || exit 1
trail=$(start_run "fix the parser")
bash "$T" log stage build ok evidence
bash "$T" finish done ship reason
assert_eq "$(wc -l < "$trail" | tr -d ' ')" "4" "a run writes a header and three rows"
assert_eq "$(awk -F'\t' 'NF != 7' "$trail" | wc -l | tr -d ' ')" "0" "every row has seven columns"
assert_eq "$(awk -F'\t' 'NR==2 {print $3 "|" $6 "|" $7}' "$trail")" "fix|fix the parser|PR open" \
  "the start row holds the route, the request and the predicate"
assert_eq "$(awk -F'\t' 'NR==3 {print $4 "|" $5}' "$trail")" \
  "$(git symbolic-ref --short HEAD)|$(git rev-parse HEAD)" "a row records the branch and the full HEAD"
assert_eq "$(rc_of bash "$T" latest)" "3" "a finished run is not latest"
assert_eq "$(bash "$T" latest 2>/dev/null)" "no-open-run" "latest names why"
case "$trail" in "$(git rev-parse --absolute-git-dir)/ensemble/conductor/"*.tsv) pass "the trail sits under the git dir" ;;
  *) fail "the trail must sit under the git dir" "$trail" ;; esac

# --- a hostile value stays on one row ---
R=$(fresh_repo hostile); cd "$R" || exit 1
trail=$(start_run "one")
bash "$T" log decision route "a$(printf '\t')b" "line1
line2"
assert_eq "$(wc -l < "$trail" | tr -d ' ')" "3" "a newline does not add a row"
assert_eq "$(awk -F'\t' 'NR==3 {print NF "|" $6 "|" $7}' "$trail")" "7|a b|line1 line2" \
  "tabs and newlines become single spaces"

# --- text the shell must not run is stored as written ---
marker="$SCRATCH/injected"
bash "$T" log decision route 'quote'\''s' "\$(touch $marker) \`touch $marker\`
TXT
)"
assert_eq "$(tail -n 1 "$trail" | cut -f6)" "quote's" "a single quote survives"
assert_eq "$(tail -n 1 "$trail" | cut -f7)" "\$(touch $marker) \`touch $marker\` TXT )" "shell syntax is stored as data"
[ ! -e "$marker" ] && pass "nothing in the value ran" || fail "a logged value ran"

# --- a second start supersedes ---
err=$(start_run "two" 2>&1 >/dev/null)
case "$err" in *"$trail"*) pass "a second start names the run it closed" ;;
  *) fail "a second start must name the run it closed" "$err" ;; esac
assert_eq "$(tail -n 1 "$trail" | cut -f2)" "superseded" "the first run gets a superseded row"
second=$(bash "$T" latest)
[ "$second" != "$trail" ] && pass "latest is the new run" || fail "latest must be the new run"

# --- stop, resume, finish ---
R=$(fresh_repo cycle); cd "$R" || exit 1
trail=$(start_run "cycle")
bash "$T" finish stopped build reason
assert_eq "$(bash "$T" latest)" "$trail" "a stopped run is still latest"
assert_eq "$(rc_of bash "$T" log stage build ok x)" "3" "log refuses a stopped run"
assert_eq "$(rc_of bash "$T" finish done ship x)" "3" "finish refuses a stopped run"
bash "$T" resume >/dev/null
assert_eq "$(tail -n 1 "$trail" | cut -f2)" "resume" "resume appends its row"
assert_eq "$(rc_of bash "$T" log stage build ok x)" "0" "resume makes log work again"
bash "$T" finish done ship x
assert_eq "$(rc_of bash "$T" latest)" "3" "finish done leaves nothing to resume"
assert_eq "$(rc_of bash "$T" resume)" "3" "resume with nothing live exits 3"

# --- a new run closes a stopped one ---
trail=$(start_run "old"); bash "$T" finish stopped build reason
new=$(start_run "new" 2>/dev/null)
assert_eq "$(tail -n 1 "$trail" | cut -f2)" "superseded" "start closes a stopped run"
assert_eq "$(bash "$T" latest)" "$new" "and latest is the new run"

# --- a failed write fails, and start does not spin ---
R=$(fresh_repo readonly); cd "$R" || exit 1
trail=$(start_run "stuck"); chmod 444 "$trail"
if [ -w "$trail" ]; then
  pass "skipped: this user can write a read-only file"
else
  assert_eq "$(rc_of bash "$T" log stage build ok x)" "1" "log exits 1 on a failed write"
  bash "$T" start --request r --route fix --done-when d >/dev/null 2>&1 & p=$!
  for _ in 1 2 3 4 5 6 7 8 9 10; do kill -0 "$p" 2>/dev/null || break; sleep 1; done
  if kill -0 "$p" 2>/dev/null; then
    kill "$p"; fail "start must not spin when it cannot close a live run"
  else
    wait "$p"; assert_eq "$?" "1" "start exits 1 when it cannot close a live run"
  fi
fi
chmod 644 "$trail"

# --- usage and state errors ---
R=$(fresh_repo errors); cd "$R" || exit 1
assert_eq "$(rc_of bash "$T" log stage build ok x)" "3" "log with no run exits 3"
assert_eq "$(rc_of bash "$T" finish done ship x)" "3" "finish with no run exits 3"
start_run "errors" >/dev/null
assert_eq "$(rc_of bash "$T" log bogus x y z)" "2" "an unknown event exits 2"
assert_eq "$(rc_of bash "$T" log stage nowhere ok x)" "2" "an unknown stage exits 2"
assert_eq "$(rc_of bash "$T" log stage build done x)" "2" "a stage row's what is ok, skipped or failed"
assert_eq "$(rc_of bash "$T" start --request r --route elsewhere --done-when d)" "2" "an unknown route exits 2"
assert_eq "$(rc_of bash "$T" start --route fix)" "2" "start without a request exits 2"
assert_eq "$(rc_of bash "$T" finish maybe ship x)" "2" "an unknown finish state exits 2"

# --- outside a repo ---
mkdir -p "$SCRATCH/plain"; cd "$SCRATCH/plain" || exit 1
for sub in "start --request r --route fix --done-when d" "log stage build ok x" "finish done ship x" latest resume; do
  # shellcheck disable=SC2086
  rc=$(rc_of env GIT_CEILING_DIRECTORIES="$SCRATCH" bash "$T" $sub)
  assert_eq "$rc" "1" "outside a repo, $sub exits 1"
done
assert_eq "$(find "$SCRATCH/plain" -type f | wc -l | tr -d ' ')" "0" "outside a repo nothing is written"

# --- linked worktree ---
R=$(fresh_repo main); cd "$R" || exit 1
git worktree add -q "$SCRATCH/linked" -b linked
( cd "$SCRATCH/linked" && start_run "in the worktree" >/dev/null )
assert_eq "$(cd "$SCRATCH/linked" && rc_of bash "$T" latest)" "0" "a linked worktree sees its own run"
assert_eq "$(rc_of bash "$T" latest)" "3" "the main checkout does not see the worktree's run"

# next is a read. Use real trails so the writer and reader share the same format.
R=$(fresh_repo decisions); cd "$R" || exit 1
git branch -M main
git remote add origin "$SCRATCH/unreachable"
git update-ref refs/remotes/origin/main HEAD
git symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/main
trail() { bash "$T" "$@"; }
begin() {
  run=$(trail start --request 'request' --route "$1" --done-when 'done' 2>/dev/null) || exit 1
  id=${run##*/}; id=${id%.tsv}
  if [ "$#" = 2 ]; then trail log decision route options "$2"; fi
}
decision() {
  local query=$1 label=$2 result
  shift 2
  if result=$(trail next --json "$@") && printf '%s' "$result" | jq -e "$query" >/dev/null; then
    pass "$label"
  else
    fail "$label" "$result"
  fi
}
assert_eq 3 "$(rc_of trail next --json)" "no live run"
for args in 'next' 'next --resume' 'next --json extra' 'next --json --resume --resume'; do
  assert_eq 2 "$(rc_of trail $args)" "reject $args"
done
begin plan
decision '.action=="stop" and .requires==[]' 'missing options cannot become permission'
for flags in 'none --no-watch' 'remote_present local_only' '--auto-merge' 'unknown' '--plan' '--no-watch remote_present'; do
  begin plan "$flags"
  decision '.action=="stop"' "reject invalid options: $flags"
done
begin plan 'remote_present --no-watch --no-ship --no-watch'
decision '.options==["--no-ship","--no-watch"] and .requires==["plan_source_check"] and .plan_source==null' 'normalize restrictions'
source_path='docs/plans/one $(touch injected) two.md'
trail log stage plan skipped "$source_path"
decision '.stage=="build" and .action=="check" and .requires==["build_audit"]' 'supplied plan bypasses Plan'
assert_eq "$source_path" "$(trail next --json | jq -r .plan_source)" 'plan path is opaque data'
[ ! -e injected ] && pass 'no shell execution' || fail 'executed plan path'
trail log stage build ok 'audit and trailer'
cp "$run" "$SCRATCH/snapshot"
decision '.action=="check" and .stage=="qa" and .requires==["browser_qa"]' 'Plan and Build lead to QA'
decision ".run_id==\"$id\" and .route==\"plan\"" 'stable identity'
cmp -s "$run" "$SCRATCH/snapshot" && pass 'two reads leave trail byte-identical' || fail 'read mutated trail'
trail log stage qa failed 'cart'
decision '.action=="stop" and .requires==[]' 'failure ends this attempt'
decision '.action=="check" and .stage=="qa"' 'explicit retry checks failed QA' --resume
trail resume >/dev/null
trail log decision qa started "$id"
qa_required
qa_check pass --page "$qa_page"
trail log stage qa ok "$qa_summary"
decision '.action!="stop"' 'later success clears the failure'
for route in brainstorm foundation; do
  begin "$route" local_only
  decision ".stage==\"$route\" and .requires==[\"stage_result\"]" "single $route"
  trail log stage "$route" ok done
  decision '.action=="finish" and .stage==null and .requires==[]' "finish $route"
done
begin fix remote_present
decision '.stage=="fix" and .requires==["pr_reconcile"]' 'Fix requires reconciliation'
trail log decision fix started "$id"
trail log decision route plan risk
decision '.route=="plan" and .stage=="plan" and .action=="check"' 'interrupted reroute is already Plan'
trail log stage fix skipped 'en-fix: needs-plan clean risk'
trail log stage plan skipped ENG-123
decision '.stage=="build" and .plan_source=="ENG-123"' 'published Linear plan'
begin plan '--plan docs/my file.md --no-watch'
decision '.action=="stop"' 'cannot guess legacy plan evidence'
trail log stage plan skipped 'docs/my file.md'
decision '.stage=="build" and .options==["--no-watch"]' 'legacy path matches evidence exactly'
begin plan '--plan a.md --plan b.md'
trail log stage plan skipped a.md
decision '.action=="stop"' 'ambiguous legacy plan'
# A row `next` would stop on for good is refused before it is written, so one
# misplaced entry cannot end a run.
refuse_order() { # <label> <stage the message names> <log args...>
  local label=$1 expected=$2 error
  shift 2
  cp "$run" "$SCRATCH/before"
  error=$(trail log "$@" 2>&1)
  assert_exit_code 3 "$?" "$label"
  assert_contains "$error" "current stage: $expected" "$label names the current stage"
  cmp -s "$run" "$SCRATCH/before" && pass "$label leaves the trail unchanged" || fail "$label changed the trail"
}
begin plan none
refuse_order 'a stage before its turn' plan stage build ok unexpected
begin plan remote_present
trail log stage plan skipped plan.md
trail log decision build started "$id"
trail log stage build ok audited
refuse_order 'a second Build result' qa stage build ok again
refuse_order 'a Build failure after it passed' qa stage build failed 'open decision'
refuse_order 'a Build redispatch after it passed' qa decision build redispatch 'needs-decision: U1: which?'
refuse_order 'a Build start after it passed' qa decision build started "$id"
refuse_order 'a later stage out of turn' qa stage learn skipped quiet
decision '.action=="check" and .stage=="qa"' 'the run still continues to QA after every refusal'
trail log decision build call 'wording: short, over long'
trail log question build 'which?' 'one'
decision '.action=="check" and .stage=="qa"' 'a call or question about a passed stage is still recorded'
# A trail that was already broken is not repaired, and its rows are not judged.
printf 'ts\tstage\tbuild\tmain\t%s\tok\tagain\n' "$(git rev-parse HEAD)" >>"$run"
decision '.action=="stop" and .reason=="invalid-order"' 'an out-of-order row in an older trail still stops' --resume
begin plan none
trail log stage plan skipped ''
decision '.action=="stop"' 'skip needs evidence'
begin plan remote_present
trail log stage plan ok plan.md
trail log stage build skipped bypass
decision '.action=="stop"' 'never bypass Build audit'
begin plan remote_present
trail log stage plan ok plan.md
trail log stage build ok verified
qa_isolated
trail log stage qa skipped 'needs_browser false'
decision '.stage=="learn" and .requires==["learn_signal"]' 'learn follows QA'
trail log stage learn skipped quiet
trail log decision ship started "$id"
decision '.action=="stop" and .reason=="interrupted"' 'interrupted Ship cannot run automatically'
decision '.action=="check" and .stage=="ship" and .requires==["pr_reconcile"]' 'explicit Ship recovery' --resume
trail finish stopped ship interrupted
decision '.action=="stop"' 'stopped run needs resume'
decision '.stage=="ship" and .action=="check"' 'resume stopped Ship' --resume

# Recovery never authorizes a push or refreshes a completed stage.
commit_change() { git -c user.name=t -c user.email=t@t commit -qm "$1" --allow-empty; }
before_ship() {
  begin plan "$1"
  trail log stage plan ok plan.md
  trail log stage build ok audited
  qa_isolated
  trail log stage qa skipped 'needs_browser false'
  trail log stage learn skipped quiet
}
before_ship none
decision '.stage=="ship" and .requires==["pr_reconcile","confirm_remote"]' 'legacy Ship requires a decision'
before_ship '--no-ship --no-watch'
decision '.action=="finish" and .requires==[] and .options==["--no-ship","--no-watch"]' 'no-watch cannot override no-ship'
before_ship 'local_only --no-watch'
decision '.action=="finish" and .options==["local_only","--no-watch"]' 'new remote cannot revoke saved local_only'
before_ship remote_present
git remote remove origin
decision '.action=="finish" and .options==["local_only"]' 'removing a remote disables Ship'
git remote add origin "$SCRATCH/unreachable"
git update-ref refs/remotes/origin/main HEAD
git symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/main
begin fix none
decision '.requires==["pr_reconcile","confirm_remote"]' 'legacy Fix can push'
begin fix 'remote_present --no-ship'
decision '.requires==["pr_reconcile"] and .options==["--no-ship"]' 'no remote question on no-ship Fix'
before_ship remote_present
cp "$run" "$SCRATCH/pre-drift"
echo changed > tracked
git add tracked
decision '.action=="stop" and .reason=="dirty"' 'tracked edits stop the attempt' --resume
git reset -q -- tracked
git checkout -qb other
decision '.action=="stop" and .reason=="changed-head"' 'changed branch at same commit'
git checkout -q main
commit_change drift
decision '.action=="stop" and .reason=="changed-head"' 'new HEAD after QA and Learn'
cmp -s "$SCRATCH/pre-drift" "$run" && pass 'no row appended on drift' || fail 'drift changed trail'
begin plan remote_present
trail log stage plan ok 'plan.md'
git checkout -qb feature
commit_change build
decision '.stage=="build" and .action=="check"' 'descendant of Plan may continue Build' --resume
trail log stage build ok verified
trail log decision qa started "$id"
qa_required
qa_check pass --page "$qa_page"
trail log stage qa ok "$qa_summary"
commit_change unexpected
decision '.action=="stop" and .reason=="changed-head"' 'even a descendant after QA stops'
begin plan remote_present
trail log stage plan ok 'plan.md'
git checkout -q main
decision '.action=="stop" and .reason=="diverged"' 'non-descendant after Plan stops'
git checkout -q feature
begin fix remote_present
trail log decision fix started "$id"
decision '.action=="stop" and .reason=="committed-fix"' 'committed Fix stops even with resume' --resume
trail resume >/dev/null
decision '.action=="stop"' 'a resume row cannot launder committed Fix' --resume
git checkout -q main
git update-ref refs/remotes/origin/main HEAD
begin fix remote_present
trail log decision fix started "$id"
decision '.stage=="fix" and .requires==["pr_reconcile"] and .action=="check"' 'uncommitted interrupted Fix needs external PR check' --resume
cp "$run" "$SCRATCH/pre-failure"
mkdir -p "$SCRATCH/no-status"
cat > "$SCRATCH/no-status/git" <<EOF_GIT
#!/bin/sh
[ "\$1" != status ] || exit 42
exec "$(command -v git)" "\$@"
EOF_GIT
chmod +x "$SCRATCH/no-status/git"
assert_eq 1 "$(rc_of env PATH="$SCRATCH/no-status:$PATH" bash "$T" next --json --resume)" 'an unreadable Git fact exits 1'
cmp -s "$SCRATCH/pre-failure" "$run" && pass 'Git failure leaves trail intact' || fail 'Git failure changed trail'

before_ship remote_present
trail log decision ship started "$id"
git remote remove origin
decision '.action=="stop" and .reason=="unconfirmed-ship"' 'remote loss cannot certify a possible push' --resume
begin fix local_only
trail log decision fix started "$id"
commit_change local
decision '.action=="stop" and .reason=="committed-fix"' 'a commit on local main also blocks Fix recovery' --resume

report
