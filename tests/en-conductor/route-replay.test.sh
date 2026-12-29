#!/usr/bin/env bash
# Replay the host boundary with the real trail and a local PR lookup.
set -u
root=$(cd "$(dirname "$0")/../.." && pwd)
. "$root/tests/lib/assert.sh"
. "$root/tests/en-conductor/qa-fixture.sh"
TEST_NAME='Conductor route replay'
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
cd "$scratch" || exit 1
git init -q -b main
git -c user.name=test -c user.email=test@example.test commit -q --allow-empty -m base
git remote add origin "$scratch/offline"
git update-ref refs/remotes/origin/main HEAD
git symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/main
trail() { bash "$root/skills/en-conductor/scripts/ensemble-conductor-trail" "$@"; }
start() {
  file=$(trail start --route "$1" --request work --done-when verified 2>/dev/null) || exit 1
  id=${file##*/}; id=${id%.tsv}
  trail log decision route options "$2"
}
check() {
  local expected=$1 json
  shift
  json=$(trail next --json "$@") || { fail "read $expected"; return 1; }
  assert_eq "$expected" "$(jq -r '[.action,.stage,.requires[]]|map(select(.!=null))|join(" ")' <<<"$json")" "next $expected"
}
started() { trail log decision "$1" started "$id"; }
pr_lookup() { printf '%s\n' "$pr"; }
try_ship() {
  local json
  json=$(trail next --json --resume) || return 1
  jq -e --arg id "$id" '.run_id==$id and .action=="check" and .stage=="ship" and .requires==["pr_reconcile"]' <<<"$json" >/dev/null || return 1
  [ "$(pr_lookup)" = absent ] || return 1
  started ship && echo ship >> dispatches
}
# A trail written while QA was a stage replays exactly as it did then.
old=$(mktemp -d "$scratch/old.XXXXXX")
(
  cd "$old" || exit 1
  git init -q -b work
  git -c user.name=test -c user.email=test@example.test commit -q --allow-empty -m base
  git remote add origin "$old/offline"
  for kind in passed skipped failed unprefixed; do
    old_qa_trail "$kind" >/dev/null || exit 1
    { trail next --json; trail next --json --resume; } | jq -cS . >"$kind.now"
    cmp "$kind.now" "$QA_TRAILS/$kind.json" >&2 || exit 1
  done
)
assert_exit_code 0 "$?" 'old trails with QA passed, skipped, failed or unproven replay unchanged'
# Break the target: a reader that ignores the QA row must not match.
(
  cd "$old" || exit 1
  file=$(old_qa_trail failed)
  grep -v $'\tqa\t' "$file" >stripped && mv stripped "$file"
  trail next --json | jq -cS . | cmp -s - <(head -1 "$QA_TRAILS/failed.json")
)
[ "$?" != 0 ] && pass 'the comparison depends on the QA rows' || fail 'dropping the QA rows changed nothing'

# A new QA row is refused whatever it says, and the run can still be closed.
start plan 'remote_present --no-ship'
trail log stage plan skipped plan.md
trail log stage build ok 'verdict: ok'
check finish
for row in 'stage qa ok' 'stage qa skipped' 'stage qa failed' 'decision qa started' 'decision qa fallback' 'question qa which'; do
  cp "$file" before
  # shellcheck disable=SC2086
  error=$(trail log $row "$id" 2>&1)
  assert_exit_code 3 "$?" "refuse $row"
  assert_contains "$error" 'retired-stage: Build verifies' "name the retired stage for $row"
  cmp -s "$file" before && pass "$row wrote nothing" || fail "$row changed the trail"
done
trail finish stopped qa 'retired stage'
assert_exit_code 0 "$?" 'a run stopped inside QA can be closed'
assert_eq qa "$(tail -1 "$file" | cut -f3)" 'the close names the stage it stopped at'
# An older trail that stopped before QA has no verification on record. It goes on
# to Learn, and Ship is what refuses the branch.
start plan remote_present
trail log stage plan skipped plan.md
trail log stage build ok 'verdict: ok; review-verdict in log'
trail finish stopped qa interrupted
check 'stop learn'
check 'check learn learn_signal' --resume

# The worktree can change after a good check but before the dispatch marker.
start plan remote_present
trail log stage plan skipped 'docs/plans/active/cart.md'
started build
git -c user.name=test -c user.email=test@example.test commit -q --allow-empty -m build
trail log stage build ok 'verdict: ok'
check 'check learn learn_signal'
git checkout -qb drift
if started learn 2>/dev/null; then fail 'accepted changed branch'; else pass 'branch drift blocks Learn'; fi
git checkout -q main
started learn || fail 'current Build commit must allow Learn'
trail log stage learn skipped quiet
check 'check ship pr_reconcile'
cp "$file" before
git -c user.name=test -c user.email=test@example.test commit -q --allow-empty -m drift
if started ship 2>/dev/null; then fail 'accepted changed HEAD'; else pass 'HEAD drift blocks Ship'; fi
cmp -s before "$file" && pass 'refusal writes no marker' || fail 'stale marker written'
# A quiet Learn cannot certify an intervening commit as built.
start plan remote_present
trail log stage plan skipped plan.md
trail log stage build ok verified
check 'check learn learn_signal'
git -c user.name=test -c user.email=test@example.test commit -q --allow-empty -m unverified
trail log stage learn skipped quiet
check 'stop ship' --resume
if started ship 2>/dev/null; then fail 'skip refreshed identity'; else pass 'skip cannot refresh identity'; fi
git checkout -qb replay origin/main

start plan 'remote_present --no-watch'
check 'check plan plan_source_check'
started plan
trail log stage plan ok plan.md
check 'check build build_audit'
started build
trail log stage build failed 'missing review-verdict'
check 'stop build'
check 'check build build_audit' --resume
trail resume >/dev/null
started build
trail log stage build ok 'audit and trailer'
check 'check learn learn_signal'
trail log decision learn skip quiet
trail log stage learn skipped quiet
check 'check ship pr_reconcile'
started ship
trail log decision ship fallback 'agent refused'
check 'check ship pr_reconcile'
decision_reason=$(trail next --json | jq -r .reason)
assert_eq fallback "$decision_reason" "Ship fallback still requires PR lookup"
started ship
check 'stop ship'
check 'check ship pr_reconcile' --resume
assert_eq '--no-watch' "$(trail next --json --resume | jq -r '.options[0]')" 'Ship retains no-watch'
for pr in existing unknown; do
  if try_ship; then fail "dispatched Ship with $pr PR"; else pass "no repeat with $pr PR"; fi
done
[ ! -e dispatches ] && pass 'local PR double refuses replay' || fail 'local PR double dispatched Ship'
trail resume >/dev/null
trail log stage ship failed blocked
check 'stop ship'
trail finish stopped ship blocked
pr=absent
check 'check ship pr_reconcile' --resume
trail resume >/dev/null
try_ship || fail 'resume after proven absence'
trail log stage ship ok confirmed
check finish
trail finish done ship confirmed
trail next --json --resume >/dev/null
assert_exit_code 3 "$?" 'no resume after done'
assert_eq ship "$(cat dispatches)" 'only one dispatch after reconciliation'

start fix 'remote_present --no-ship'
started fix
trail log decision route plan risk
check 'check plan plan_source_check'
trail log stage fix skipped 'en-fix: needs-plan clean risk'
trail log stage plan skipped 'docs/given plan.md'
check 'check build build_audit'
started build
trail log decision build fallback 'agent refused'
check 'check build build_audit'
started build
trail log decision build redispatch 'gate_required: U2'
check 'check build build_audit'
started build
trail log stage build ok verified
check finish
assert_eq 1 "$(grep -c $'\tstage\tbuild\t' "$file")" 'fallback completes Build once'
start fix remote_present
started fix
trail log decision fix redispatch 'which? one'
check 'check fix pr_reconcile'
assert_eq redispatch "$(trail next --json | jq -r .reason)" "decision resumes the same Fix"
started fix
trail log stage fix failed 'en-fix: needs-plan edited auth'
check 'stop fix'
git -c user.name=test -c user.email=test@example.test commit -q --allow-empty -m edits
check 'stop fix' --resume
old=$id
start brainstorm local_only
if trail log decision brainstorm started "$old" 2>/dev/null; then fail 'accepted stale run ID'; else pass 'stale writer refused'; fi
check 'check brainstorm stage_result'
started brainstorm
trail log stage brainstorm ok design
check finish
start fix local_only
for attempt in 1 2 3; do
  started fix
  trail log decision fix redispatch answer
done
check 'stop fix' --resume
assert_eq redispatch-limit "$(trail next --json --resume | jq -r .reason)" "no third Fix redispatch"
start foundation local_only
check 'check foundation stage_result'
started foundation
echo 'updated foundation' > foundation.md
git add foundation.md
trail log stage foundation ok foundation
check finish
check stop --resume
report
