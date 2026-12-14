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
# A local run must clear browser QA even though it cannot ship.
browser_run() {
  start plan 'remote_present --no-ship'
  trail log stage plan skipped plan.md
  trail log stage build ok audited
  started qa || exit 1
}
refuse_qa() {
  local reason=$1
  shift
  cp "$file" before
  local error
  error=$(trail log stage qa "$@" 2>&1)
  assert_exit_code 3 "$?" "$reason"
  assert_contains "$error" "${qa_error:-ensemble-conductor-trail:}" "explain the refusal"
  cmp -s "$file" before && pass 'refusal leaves the trail unchanged' || fail 'refusal changed trail'
}
browser_run
refuse_qa 'dispatch cannot become a skip' skipped 'needs_browser false'
refuse_qa 'missing driver cannot pass' ok 'browser phase skipped: no driver'
qa_fixture
mkdir no-python
for name in git bash ls awk tail grep; do ln -s "$(command -v "$name")" "no-python/$name"; done
cp "$file" before
PATH="$PWD/no-python" trail log stage qa ok "$qa_summary" 2>no-python.log
assert_exit_code 3 "$?" 'missing Python refuses QA success'
assert_contains "$(cat no-python.log)" 'python3' 'identify missing validator'
cmp -s before "$file" && pass 'missing Python leaves trail intact' || fail 'missing Python changed trail'
qa_error='selected flow IDs' refuse_qa 'same count with the wrong ID' ok "$(printf '%s' "$qa_summary" | sed 's/"B1"/"F2"/')"
refuse_qa 'missing checks' ok "${qa_summary/checks: pass/checks: failed}"
refuse_qa 'missing selection' ok "${qa_summary/selected:/unknown:}"
qa_fixture
for name in index.html flows.json; do
  qa_fixture
  artifact="$qa_dir/$name"
  python3 - "$file" "$artifact" <<'PY'
import os, sys
stamp = os.stat(sys.argv[1]).st_mtime_ns
os.utime(sys.argv[2], ns=(stamp, stamp))
PY
  qa_error='missing, linked or stale QA file' refuse_qa 'evidence must be newer than dispatch even within a second' ok "$qa_summary"
done
stale="$PWD/.test-output/qa/20000101T000000Z"
mkdir -p "$stale"
echo '<html>stale</html>' >"$stale/index.html"
jq '.run_id="20000101T000000Z"' "$qa_file" >"$stale/flows.json"
qa_error='stale QA run' refuse_qa 'fresh copy of a previous run' ok "${qa_summary%; page:*}; page: $stale/index.html"
qa_fixture
outside="$PWD/elsewhere/.test-output/qa/${qa_dir##*/}"
mkdir -p "$outside"
cp "$qa_file" "$qa_page" "$outside/"
qa_error='unexpected QA page' refuse_qa 'wrong output root' ok "${qa_summary%; page:*}; page: $outside/index.html"
refuse_qa 'reject an empty selection' ok "0 flows: 0 Pass, 0 Fail, 0 Skip; 0 bugs fixed; link: none: local; page: $qa_page"
refuse_qa 'reject mismatched report totals' ok "${qa_summary/1 Pass/2 Pass}"
refuse_qa 'reject a missing share reason' ok "${qa_summary/none: local only/none: }"
qa_error='invalid QA link' refuse_qa 'reject a non-web link' ok "${qa_summary/none: local only/file:local}"
for filter in '.flows=[]' '.flows[0].id=""' '.flows[0].outcome="Fail"' '.flows[0].outcome="Skip"' \
  '.flows[0].outcome="pending"' '.run_id="other"' 'del(.flows[0].id)'; do
  qa_fixture
  jq "$filter" "$qa_file" > tmp.json && mv tmp.json "$qa_file"
  refuse_qa "$filter" ok "$qa_summary"
done
qa_fixture
jq '.flows+=.flows' "$qa_file" >tmp.json && mv tmp.json "$qa_file"
two="2 flows: 2 Pass, 0 Fail, 0 Skip; 0 bugs fixed; checks: pass; selected: [\"B1\",\"F2\"]; link: https://example.org/cart; page: $qa_page"
refuse_qa 'two flows cannot share an ID' ok "$two"
echo invalid >"$qa_file"
refuse_qa 'unreadable ledger' ok "$qa_summary"
qa_fixture
mv "$qa_file" proof
ln -s "$PWD/proof" "$qa_file"
refuse_qa 'linked ledger' ok "$qa_summary"
rm "$qa_file"
qa_fixture
touch -t 200101010101 "$qa_page"
refuse_qa 'a current run ID cannot rescue stale HTML' ok "$qa_summary"
rm "$qa_page"
refuse_qa 'missing page' ok "$qa_summary"
qa_fixture
refuse_qa 'parent traversal' ok "${qa_summary%index.html}../${qa_dir##*/}/index.html"
trail log stage qa failed 'browser phase skipped: no usable driver'
check 'stop qa'
trail finish stopped qa unavailable
check 'check qa browser_qa' --resume
trail resume >/dev/null
qa_error='fresh QA dispatch required' refuse_qa 'resume requires a new dispatch' ok "$qa_summary"
refuse_qa 'failed QA cannot become a skip' skipped 'needs_browser false'
started qa
refuse_qa 'prior attempt cannot be replayed' ok "$qa_summary"
trail log decision qa fallback interrupted
qa_error='fresh QA dispatch required' refuse_qa 'fallback requires a new dispatch' ok "$qa_summary"
started qa
qa_required
refuse_qa 'missing browser proof' ok "$qa_summary"
jq '.flows += [{"id":"F2","outcome":"Pass"}]' "$qa_file" >tmp.json && mv tmp.json "$qa_file"
qa_check pass --page "$qa_page"
trail log stage qa ok "2 flows: 2 Pass, 0 Fail, 0 Skip; 0 bugs fixed; checks: pass; selected: [\"B1\",\"F2\"]; link: https://example.org/cart; page: $qa_page" || fail 'two fresh flows'
rm "$qa_file" "$qa_page"
check finish
check finish --resume
browser_run
printf 'ts\tstage\tqa\t%s\t%s\tok\tpassed\n' "$(git branch --show-current)" "$(git rev-parse HEAD)" >>"$file"
assert_eq unverified-qa "$(trail next --json --resume | jq -r .reason)" 'legacy prose does not prove browser coverage'
start plan 'remote_present --no-ship'
trail log stage plan skipped plan.md
trail log stage build ok verified
refuse_qa 'ambiguous skip' skipped 'no driver'
refuse_qa 'browser checks cannot be skipped' skipped 'needs_browser false'
qa_isolated
trail log stage qa skipped 'needs_browser false'
check finish

# The worktree can change after a good check but before the dispatch marker.
start plan remote_present
trail log stage plan skipped 'docs/plans/active/cart.md'
started build
git -c user.name=test -c user.email=test@example.test commit -q --allow-empty -m build
trail log stage build ok 'verdict: ok'
check 'check qa browser_qa'
git checkout -qb drift
if started qa 2>/dev/null; then fail 'accepted changed branch'; else pass 'branch drift blocks QA'; fi
git checkout -q main
started qa || fail 'current Build commit must allow QA'
qa_required
qa_check pass --page "$qa_page"
trail log stage qa ok "$qa_summary"
trail log stage learn skipped quiet
check 'check ship pr_reconcile'
cp "$file" before
git -c user.name=test -c user.email=test@example.test commit -q --allow-empty -m drift
if started ship 2>/dev/null; then fail 'accepted changed HEAD'; else pass 'HEAD drift blocks Ship'; fi
cmp -s before "$file" && pass 'refusal writes no marker' || fail 'stale marker written'
# A quiet Learn cannot certify an intervening commit as QA-tested.
start plan remote_present
trail log stage plan skipped plan.md
trail log stage build ok verified
started qa
qa_required
qa_check pass --page "$qa_page"
trail log stage qa ok "$qa_summary"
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
check 'check qa browser_qa'
started qa
trail log stage qa failed 'cart failed'
trail finish stopped qa failed
check 'stop qa'
check 'check qa browser_qa' --resume
trail resume >/dev/null
started qa
qa_required
qa_check pass --page "$qa_page"
trail log stage qa ok "$qa_summary"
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
check 'check qa browser_qa'
qa_isolated
trail log stage qa skipped 'needs_browser false'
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
