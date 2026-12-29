#!/usr/bin/env bash
# ensemble-verify-check: how deep to verify, one result per check, and when
# earlier proof still holds. Runs the helper against scratch repositories.
set -u
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
. "$ROOT/tests/lib/assert.sh"

TOOL="${VERIFY_CHECK_TOOL:-$ROOT/skills/en-qa/scripts/ensemble-verify-check}"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

# --- helpers -------------------------------------------------------------

put() { mkdir -p "$(dirname "$1")"; echo "${2:-$RANDOM$RANDOM}" >"$1"; }
commit() { git add -A && git commit -qm "${1:-change}"; }
check() { "$TOOL" "$1" --base refs/remotes/origin/main "${@:2}"; }
verdict() { check verdict | jq -r .verdict; }
status() { check show | jq -r ".checks.$1.status"; }

# A fresh repo on branch `work`, with origin/main at its first commit.
repo() {
  local dir="$TMP/$1"
  mkdir "$dir" && cd "$dir" || exit 1
  git init -q -b main
  git config user.name tester
  git config user.email verify@example.invalid
  printf '.test-output/\n' >.gitignore
  put src/app.py one
  put docs/a.md one
  commit base
  git update-ref refs/remotes/origin/main HEAD
  git switch -qc work
}

refuses() { # name, message fragment, command...
  local name=$1 want=$2 out rc
  shift 2
  out=$("$@" 2>&1 </dev/null); rc=$?
  assert_exit_code 1 "$rc" "$name exits 1"
  assert_contains "$out" "verify-check: " "$name names the helper"
  assert_contains "$out" "$want" "$name says why"
}

record() { check record "${@:2}" <<<"$1"; }
refuses_record() { # name, fragment, json, args...
  local name=$1 want=$2 json=$3 out rc
  shift 3
  out=$(check record "$@" <<<"$json" 2>&1); rc=$?
  assert_exit_code 1 "$rc" "$name exits 1"
  assert_contains "$out" "$want" "$name says why"
}

THREE='{"reason":"cart total","required":{"B1":"Cart shows 13","C1":"POST /cart returns 13","C2":"Break: a negative quantity is refused"}}'
TWO='{"reason":"total","required":{"C1":"total prints 13","C2":"Break: a blank input is refused"}}'

# Make a run directory newer than `begin`, with every open check passing.
run_dir() {
  local id
  while id=$(date -u +%Y%m%dT%H%M%SZ); [ -e ".test-output/qa/$id" ]; do sleep 0.1; done
  RUN=".test-output/qa/$id"
  PAGE="$RUN/index.html"
  mkdir -p "$RUN"
  sleep 0.02
  echo png >"$RUN/shot.png"
  echo '<p>run</p>' >"$PAGE"
  check show | jq --arg id "$id" '{run_id:$id, flows:[.checks | to_entries[] | select(.value.status == "open")
    | {id:.key, expected:.value.expected, observed:"seen", comparison:"same result", outcome:"Pass",
       screenshots:["shot.png"], command:"curl /cart"}]}' >"$RUN/flows.json"
}
edit_ledger() { jq "$1" "$RUN/flows.json" >"$RUN/new" && mv "$RUN/new" "$RUN/flows.json"; }
settle() { check settle --page "$PAGE"; }
pass_run() { check begin >/dev/null && run_dir && settle >/dev/null; }

# --- a verified branch ---------------------------------------------------

test_verified_then_what_still_holds() {
  repo holds
  put src/app.py two; commit
  record "$THREE" >/dev/null
  assert_eq missing "$(verdict)" "recorded but not run is missing"
  pass_run
  assert_eq '["verified",3,1,"browser"]' "$(check verdict | jq -c '[.verdict,.checks,.runs,.depth]')" "three checks, one run"
  check verify >/dev/null; assert_exit_code 0 $? "verify accepts it"

  put docs/a.md two; commit docs
  mkdir -p docs/plans/active docs/plans/completed; put docs/plans/active/P1.md; commit plan
  git mv docs/plans/active/P1.md docs/plans/completed/P1.md; commit move
  check verify >/dev/null; assert_exit_code 0 $? "docs and a plan move keep the proof"

  git switch -q main; put src/other.py; commit other; git update-ref refs/remotes/origin/main HEAD; git switch -q work
  check verify >/dev/null; assert_exit_code 0 $? "a moved base keeps the proof"

  put src/app.py three; git add src
  refuses "changed app code" "src/app.py" check verify
  assert_eq stale "$(verdict)" "changed app code is stale"
  refuses "begin on a stale record" "affected" check begin
  assert_eq stale "$(verdict)" "a refused begin leaves the stored tree alone"
  refuses_record "record without affected" "src/app.py" '{"reason":"fix"}'
  refuses_record "an unknown affected check" "C9" '{"reason":"fix","affected":["C9"]}'
  refuses_record "naming no affected check" "at least one" '{"reason":"refactor only","affected":[]}'
  assert_eq stale "$(verdict)" "and the proof stays stale"
  record '{"reason":"rounding only","affected":["C1"]}' >/dev/null
  assert_eq '["B1","C2"]' "$(check show | jq -c '[.checks|to_entries[]|select(.value.carried)|.key]')" "the others are carried"
  assert_eq open "$(status C1)" "the affected check is open"
  pass_run
  assert_eq '["verified",3,2,2]' "$(check verdict | jq -c '[.verdict,.checks,.carried,.runs]')" "second run settles one check"

  commit fix; git merge -q main -m merge
  assert_eq stale "$(verdict)" "merging app code from the base is stale"
  record '{"reason":"merged main","affected":"all"}' >/dev/null
  assert_eq 3 "$(check show | jq '[.checks[]|select(.status=="open")]|length')" "all opens every check"
  check begin >/dev/null; assert_exit_code 0 $? "begin follows a recorded change"
}

test_push_is_bound_to_the_frozen_tree() {
  repo push
  put src/app.py two; commit
  record "$TWO" >/dev/null; pass_run
  refuses "push before freeze" "frozen" check verify --push
  check verify --freeze >/dev/null
  check verify --push >/dev/null; assert_exit_code 0 $? "push of the frozen tree"
  put docs/a.md late; git add docs
  refuses "push with a staged edit" "frozen" check verify --push
  git commit -qm late
  refuses "push of a later tree" "frozen" check verify --push
}

# --- depth ---------------------------------------------------------------

put_all() { for path in "$@"; do put "$path"; done; git add -A; }
depth_of() { put_all "$@"; check depth | jq -r .depth; git reset -q --hard; }

test_depth_from_paths() {
  repo depth
  local app='["docs/requirements-dev.txt","docs/site/page.tsx","fixtures/seed.sql","migrations/001.sql","requirements.txt","skills/x/SKILL.md","spec/api.yaml","src/authoring/x.py","src/prompts/system.md"]'
  put_all docs/b.md README.md tests/a.test.sh web/cart.spec.ts api/test_cart.py api/conftest.py \
    pkg/tests/data.json .github/workflows/ci.yml .claude/skills/verify/scripts/start \
    apps/web/.claude/skills/verify/SKILL.md
  assert_eq '["none",[],10]' "$(check depth | jq -c '[.depth,.app_paths,.inert]')" "docs, tests, CI files and recipes are inert"
  # shellcheck disable=SC2046
  put_all $(jq -r '.[]' <<<"$app")
  assert_eq "[\"targeted\",$app]" "$(check depth | jq -c '[.depth,(.app_paths|sort)]')" "everything else is app code"
  git reset -q --hard
  assert_eq full "$(depth_of src/auth/x.py)" "an auth path is full"
  assert_eq full "$(depth_of src/billing.py)" "a payments path is full"
  assert_eq "full full targeted" "$(depth_of src/authMiddleware.ts) $(depth_of src/UserLogin.tsx) $(depth_of src/authorList.ts)" "camelCase names are read word by word"
  assert_eq "full full full" "$(depth_of src/OAuth2.ts) $(depth_of src/OAuth2Client.ts) $(depth_of src/LogIn.tsx)" "a word with a capital inside it still counts"
  put src/auth/x.py; git add -A
  assert_eq full "$(check depth | jq -r .depth)" "staged and uncommitted edits count"
  git commit -qm auth; git mv src/auth/x.py docs/x.md
  assert_eq '["src/app.py"]' "$(git mv src/app.py docs/app.md; check depth | jq -c .app_paths)" "a rename out of app code still shows"
  refuses "an unreadable base" "" "$TOOL" depth --base no-such-ref
  assert_not_contains "$("$TOOL" depth --base no-such-ref 2>&1)" '"none"' "and never prints none"
}

test_depth_from_checks_and_plan() {
  repo raise
  put src/app.py two; commit
  assert_eq targeted "$(check depth | jq -r .depth)" "no page check starts targeted"
  check begin >/dev/null
  assert_eq browser "$(record "$THREE" | jq -r .depth)" "a page check found during the attempt"
  assert_eq full "$(record '{"reason":"more","required":{"B2":"a","B3":"b","B4":"c"}}' | jq -r .depth)" "a fourth page check"
  git switch -qc planned
  printf '### U1. Cart\n- **Approach:** Recalculate\n  - Browser B1: Cart shows 13\n- **Risk:** low\n' >docs/plan.md
  assert_eq browser "$(check depth --plan docs/plan.md | jq -r .depth)" "a planned page check"
  sed -i.bak 's/Risk:\*\* low/Risk:** high/' docs/plan.md
  assert_eq full "$(check depth --plan docs/plan.md | jq -r .depth)" "a high-risk unit"
  assert_eq '{"B1":"Cart shows 13"}' "$(check begin --plan docs/plan.md | jq -c '.checks|map_values(.expected)')" "begin takes the plan's checks"
}

test_auth_words_match_review_tier() {
  local words
  words() { python3 - "$1" <<'PY'
import ast, re, sys
text = open(sys.argv[1]).read()
for name in ("auth", "payments"):
    found = re.search(r'^    "%s": (\{.*?\}),$' % name, text, re.M | re.S)
    print(name, sorted(ast.literal_eval(found[1])))
PY
  }
  words=$(words "$ROOT/skills/en-review/scripts/ensemble-review-tier")
  assert_contains "$words" "rbac" "the review tier list was read"
  assert_eq "$words" "$(words "$TOOL")" "both scripts use the same auth and payments words"
}

test_plan_markers() {
  repo markers
  put src/app.py two; commit
  local isolated='{"reason":"log","required":{"C1":"x","C2":"Break: y"}}' good=docs/plan.md
  printf '%s\n' '- Browser support includes keyboards.' '### U1. Total' '- **Approach:** Keep it.' '  ```' \
    '  - Browser B9: an example' '  ```' '  - Browser B1: Cart shows 13' >$good
  local case
  for case in 'duplicate scenario|  - Browser B1: again' 'mixed Browser|  - Browser none: log' \
      'invalid Browser|  - Browser B0: zero' 'invalid Browser| - Browser B3: indent' 'invalid Browser|  - Browser B4:  '; do
    { cat $good; echo "${case#*|}"; } >docs/bad.md
    refuses_record "marker '${case#*|}'" "${case%%|*}" "$isolated" --plan docs/bad.md
  done
  ln -s plan.md docs/linked.md
  refuses_record "a linked plan" "linked or missing" "$isolated" --plan docs/linked.md
  assert_eq '["B1","C1","C2"]' "$(record "$isolated" --plan $good | jq -c '.checks|keys')" "prose and fences are not checks"
}

# --- recording -----------------------------------------------------------

test_record_rules() {
  repo record
  put src/app.py two; commit
  refuses_record "no checks on app code" "no checks" '{"reason":"nothing to see","required":{}}'
  refuses_record "no attempt to break it" "Break: " '{"reason":"x","required":{"C1":"works"}}'
  refuses_record "a blank reason" "reason" '{"reason":" ","required":{"B1":"x"}}'
  refuses_record "a duplicate key" "duplicate" '{"reason":"x","required":{"B1":"a","B1":"b"}}'
  refuses_record "a bad ID" "expected" '{"reason":"x","required":{"F1":"a"}}'
  refuses_record "required left out" "required" '{"reason":"x"}'
  record "$THREE" >/dev/null
  refuses_record "a changed expectation" "B1" '{"reason":"x","required":{"B1":"Cart shows 14"}}'
  pass_run
  assert_eq '["pass","open"]' "$(record '{"reason":"more","required":{"C3":"reload keeps 13"}}' | jq -c '[.checks.B1.status,.checks.C3.status]')" "a new check keeps earlier results"

  git switch -qC inert refs/remotes/origin/main
  put docs/a.md two; put tests/a.test.sh; commit
  assert_eq none "$(check depth | jq -r .depth)" "docs and tests need nothing"
  record '{"reason":"docs and tests only","required":{}}' >/dev/null
  assert_eq '["not-applicable","docs and tests only"]' "$(check verdict | jq -c '[.verdict,.reason]')" "recorded as not applicable"
  check verify --freeze >/dev/null && check verify --push >/dev/null; assert_exit_code 0 $? "and it can be pushed"
  put src/app.py three; commit
  assert_eq stale "$(verdict)" "app code added later is not covered"
  check begin >/dev/null
  assert_eq '["targeted","missing"]' "$(check verdict | jq -c '[.depth,.verdict]')" "begin works it out again"
}

test_changes_during_an_attempt() {
  repo attempt
  put src/app.py two; commit
  record "$TWO" >/dev/null; check begin >/dev/null; run_dir
  put src/app.py three
  refuses "settle with an unstaged edit" "src/app.py" settle
  check show >/dev/null; assert_exit_code 0 $? "show still works"
  git add src
  refuses "settle with a staged edit" "src/app.py" settle
  refuses_record "adding a check on a changed tree" "src/app.py" '{"reason":"x","required":{"C3":"y"}}'
  git restore --staged --worktree src
  put docs/a.md staged; git add docs
  refuses_record "adding a check after an inert edit" "docs/a.md" '{"reason":"x","required":{"C3":"y"}}'
  refuses "settle after an inert edit" "docs/a.md" settle
  git restore --staged --worktree docs
  put notes.new
  assert_contains "$(settle 2>&1)" "notes.new" "a new untracked file is a warning"
  assert_eq verified "$(verdict)" "and does not block"
  put docs/a.md edited
  assert_eq '["stale",true]' "$(check verdict | jq -c '[.verdict,(.reason|contains("docs/a.md"))]')" "an unstaged edit reads stale and exits 0"
}

test_a_caller_can_leave_an_abandoned_attempt() {
  repo abandoned
  put src/app.py two; commit
  record "$TWO" >/dev/null; pass_run; check begin >/dev/null; run_dir
  put src/app.py three; git add src
  record '{"reason":"fixed after a crash","affected":"all"}' >/dev/null
  assert_exit_code 0 $? "naming the affected checks ends the old attempt"
  refuses "the old attempt" "no open attempt" settle
}

# --- settling ------------------------------------------------------------

test_settle_saves_every_result() {
  repo results
  put src/app.py two; commit
  record "$THREE" >/dev/null; check begin >/dev/null; run_dir
  edit_ledger '.flows[1] |= (.outcome="Fail" | .observed="12" | .reason="rounds down")'
  refuses "a failed check" "C1" settle
  assert_eq '["pass","failed","pass"]' "$(check show | jq -c '[.checks[].status]')" "all three results are saved"
  assert_eq '["failed",1]' "$(check verdict | jq -c '[.verdict,.runs]')" "failed"
  refuses "overriding a failure" "failed" check override --words "ship it" --unverified
  put src/app.py fixed; git add src
  record '{"reason":"round half up","required":{"C3":"13.5 stays"},"affected":["C3"]}' >/dev/null
  assert_eq '["pass","open","pass","open"]' "$(check show | jq -c '[.checks[].status]')" "a failed check is never carried"
  pass_run
  assert_eq verified "$(verdict)" "verified after the fix"
}

test_begin_opens_only_what_did_not_pass() {
  repo reopen
  put src/app.py two; commit
  record "$THREE" >/dev/null; check begin >/dev/null; run_dir
  edit_ledger '.flows[0] |= (.outcome="Fail" | .reason="wrong total")'
  settle >/dev/null 2>&1
  assert_eq '["open","pass","pass"]' "$(check begin | jq -c '[.checks[].status]')" "only the failed check opens"
}

test_settle_refuses_weak_evidence() {
  repo evidence
  put src/app.py two; commit
  record "$THREE" >/dev/null; check begin >/dev/null; run_dir
  cp "$RUN/flows.json" "$TMP/good.json"
  : >"$RUN/empty.png"; ln -s shot.png "$RUN/linked.png"; echo x >"$RUN/old.png"; touch -t 200101010101 "$RUN/old.png"
  local reason filter
  while IFS='|' read -r reason filter; do
    jq "$filter" "$TMP/good.json" >"$RUN/flows.json"
    refuses "ledger $filter" "$reason" settle
  done <<'CASES'
no result for C2|del(.flows[2])
expectation|.flows[0].expected="changed"
observation|.flows[0].observed=" "
does not match|.flows[0].expected_value="13"
comparison|del(.flows[1].comparison)
screenshot|.flows[0].screenshots=[]
screenshot|.flows[0].screenshots=["missing.png"]
screenshot|.flows[0].screenshots=["../../../src/app.py"]
screenshot|.flows[0].screenshots=["index.html"]
screenshot|.flows[0].screenshots=["empty.png"]
screenshot|.flows[0].screenshots=["linked.png"]
screenshot|.flows[0].screenshots=["old.png"]
command|del(.flows[1].command)
reason|.flows[1].outcome="Fail"
reason|.flows[1].outcome="Skip"
outcome|.flows[1].outcome="pending"
invalid flow ID|.flows += .flows
not a recorded check|.flows += [{"id":"F1","outcome":"Fail","reason":"broken"}]
invalid ledger|.run_id="old"
CASES
  # QA renders the page before it settles, and that masks both values alike.
  jq '.flows[0] |= (.observed="session_id=unexpected" | .expected_value="session_id=expected")' "$TMP/good.json" >"$RUN/flows.json"
  "$ROOT/skills/en-qa/scripts/ensemble-qa-evidence" page --run-dir "$RUN" >/dev/null 2>&1
  refuses "a mismatch between masked values" "does not match" settle
  assert_eq open "$(status B1)" "a refused ledger saves nothing"
  rm "$RUN/flows.json"; ln -s "$TMP/good.json" "$RUN/flows.json"
  refuses "a linked ledger" "linked or missing" settle
  rm "$RUN/flows.json"; cp "$TMP/good.json" "$RUN/flows.json"; touch -t 200101010101 "$RUN/flows.json"
  refuses "an old ledger" "stale" settle
  touch "$RUN/flows.json"
  settle >/dev/null; assert_exit_code 0 $? "the same ledger passes once it is fresh"
  refuses "a second settle" "no open attempt" settle
  check begin >/dev/null; touch "$PAGE" "$RUN/flows.json"
  refuses "a reused run directory" "run directory" settle
  echo altered >"$PAGE"
  refuses "evidence changed afterwards" "evidence" check verify
}

test_settle_needs_a_check() {
  repo nocheck
  put src/app.py two; commit
  check begin >/dev/null; run_dir
  refuses "settling with no checks" "no checks" settle
}

# --- blocked and overridden ----------------------------------------------

test_override() {
  repo override
  put src/app.py two; commit
  refuses "words with no record" "missing" check override --words "ship it"
  refuses "blank words" "words" check override --words "  " --unverified
  check override --words "I tested it by hand" --unverified >/dev/null
  assert_eq '["overridden","I tested it by hand"]' "$(check verdict | jq -c '[.verdict,.override]')" "a missing record accepted"
  put docs/a.md later; commit docs
  check verify >/dev/null; assert_exit_code 0 $? "docs keep the override"
  put src/app.py unseen
  assert_eq missing "$(verdict)" "an unstaged app edit is not covered"
  git restore src; put docs/a.md unstaged
  assert_eq overridden "$(verdict)" "an unstaged docs edit is"
  git restore docs
  put src/app.py three; commit
  assert_eq missing "$(verdict)" "app code ends the override"

  record "$TWO" >/dev/null; check begin >/dev/null; run_dir
  edit_ledger '.flows[0] = {id:"C1", outcome:"Skip", reason:"no test account"}'
  refuses "a blocked check" "C1" settle
  assert_eq blocked "$(verdict)" "blocked"
  refuses "verify on blocked" "no test account" check verify
  check override --words "accept the login gap" >/dev/null
  assert_eq overridden "$(verdict)" "accepted"
  refuses "accepting twice" "overridden" check override --words "again"
  put src/app.py four; commit
  assert_eq stale "$(verdict)" "stale after an app change"
  check override --words "typo fix" --unverified >/dev/null
  check verify >/dev/null; assert_exit_code 0 $? "a stale result accepted"
  record '{"reason":"typo","affected":"all"}' >/dev/null; pass_run
  assert_eq '["verified",null]' "$(check verdict | jq -c '[.verdict,.override]')" "a passing run clears it"
}

test_a_failure_cannot_be_accepted_by_reopening_it() {
  repo laundered
  put src/app.py two; commit
  record "$TWO" >/dev/null; check begin >/dev/null; run_dir
  edit_ledger '.flows[0] |= (.outcome="Fail" | .reason="prints 12")'
  settle >/dev/null 2>&1
  check begin >/dev/null
  assert_eq missing "$(verdict)" "begin reopens the failed check"
  refuses "a reopened failure" "prints 12" check override --words "ship it" --unverified
  run_dir; edit_ledger '.flows[0] = {id:"C1", outcome:"Skip", reason:"server down"}'
  settle >/dev/null 2>&1
  refuses "a failure that then could not run" "prints 12" check override --words "ship it"
  put docs/a.md later; commit docs
  refuses "a failure behind a docs commit" "prints 12" check override --words "ship it" --unverified
  put src/app.py fixed; git add src
  record '{"reason":"the total","affected":["C1"]}' >/dev/null
  check begin >/dev/null; run_dir; edit_ledger '.flows[0] = {id:"C1", outcome:"Skip", reason:"server down"}'
  settle >/dev/null 2>&1
  check override --words "fixed, the server is down" >/dev/null
  assert_eq overridden "$(verdict)" "a fix whose recheck could not run may be accepted"
}

test_an_override_covers_only_what_was_known() {
  repo narrow
  put src/app.py two; commit
  record "$TWO" >/dev/null
  check override --words "I tried both" --unverified >/dev/null
  record '{"reason":"one more","required":{"C3":"a refund prints -13"}}' >/dev/null
  assert_eq missing "$(verdict)" "a check added later is not accepted"
}

test_nothing_to_verify_is_judged_on_the_real_base() {
  repo wrongbase
  put src/app.py two; commit
  "$TOOL" record --base HEAD <<<'{"reason":"nothing changed","required":{}}' >/dev/null
  assert_eq not-applicable "$("$TOOL" verdict --base HEAD | jq -r .verdict)" "nothing changed since HEAD"
  assert_eq missing "$(verdict)" "app code since the real base needs checks"
  refuses "verify on the real base" "src/app.py" check verify
}

test_verdict_order() {
  repo order
  put src/app.py two; commit
  assert_eq '["missing",0,0]' "$(check verdict | jq -c '[.verdict,.checks,.runs]')" "no record"
  assert_eq "$(git write-tree)" "$(check verdict | jq -r .tree_hash)" "with the current tree"
  refuses "verify with no record" "missing" check verify
  record "$THREE" >/dev/null; check begin >/dev/null; run_dir
  edit_ledger '.flows[0] |= (.outcome="Skip" | .reason="no browser") | .flows[1] |= (.outcome="Fail" | .reason="500")'
  settle >/dev/null 2>&1
  assert_eq failed "$(verdict)" "failed beats blocked"
  put src/app.py three; git add src
  assert_eq failed "$(verdict)" "failed beats stale"
  record '{"reason":"fix","affected":["C1"]}' >/dev/null
  put src/app.py four; git add src
  assert_eq missing "$(verdict)" "open beats stale"
}

# --- holds and recipe ----------------------------------------------------

test_a_plan_is_followed_and_read() {
  repo followed
  plan() { printf '### U1. Cart\n\n- **Approach:** Add it.\n  - Browser B1: Cart shows 13\n' >"$1"; }
  mkdir -p docs/plans/active docs/plans/completed
  plan docs/plans/active/P1.md; put src/app.py two; commit
  local active="--plan docs/plans/active/P1.md" completed="--plan docs/plans/completed/P1.md"

  # Verified by someone who did not name the plan.
  record "$TWO" >/dev/null; pass_run
  check verify >/dev/null; assert_exit_code 0 $? "verified with no plan named"
  # shellcheck disable=SC2086
  refuses "a plan whose check was never recorded" "B1" check verify $active
  # shellcheck disable=SC2086
  assert_eq missing "$(check verdict $active | jq -r .verdict)" "its verdict is missing"
  # shellcheck disable=SC2086
  check begin $active >/dev/null; run_dir; settle >/dev/null
  # shellcheck disable=SC2086
  check verify $active >/dev/null; assert_exit_code 0 $? "one run of the plan's check settles it"

  git mv docs/plans/active/P1.md docs/plans/completed/P1.md; commit ship
  # shellcheck disable=SC2086
  check verify $completed >/dev/null; assert_exit_code 0 $? "the plan is followed to completed/"
  put src/app.py three; git add src
  # shellcheck disable=SC2086
  record '{"reason":"review repair","affected":["C1"]}' $completed >/dev/null; assert_exit_code 0 $? "a repair after the move"
  assert_eq '["B1","C2"]' "$(check show | jq -c '[.checks|to_entries[]|select(.value.carried)|.key]|sort')" "keeps the plan's check"
  pass_run; check verify >/dev/null; assert_exit_code 0 $? "and needs no plan named"
  plan docs/plans/active/P2.md
  refuses "another plan" "reconcile the plans" check verify --plan docs/plans/active/P2.md
  sed -i.bak 's/shows 13/shows 14/' docs/plans/completed/P1.md && rm docs/plans/completed/P1.md.bak
  git add docs/plans/completed
  refuses "a plan check that changed" "B1" check verify
}

test_app_code_after_nothing_to_verify() {
  repo later
  put docs/a.md two; commit docs
  record '{"reason":"docs only","required":{}}' >/dev/null
  put src/app.py two; commit
  record '{"reason":"src/app.py","affected":"all"}' >/dev/null; assert_exit_code 0 $? "recording a change that no check covers yet"
  assert_eq missing "$(verdict)" "is not proof"
  check begin >/dev/null; assert_exit_code 0 $? "and a run can start"
}

test_a_lost_tree_is_stale() {
  repo losttree
  put src/app.py two; commit
  record "$TWO" >/dev/null; pass_run
  local saved; saved=$(ls .git/ensemble/verify/*.json)
  jq '.tree = "1111111111111111111111111111111111111111"' "$saved" >new.json && mv new.json "$saved"
  assert_eq stale "$(verdict)" "a verified tree git no longer holds"
  refuses "verify on a lost tree" "no longer holds" check verify
  refuses_record "naming one check" 'must be "all"' '{"reason":"x","affected":["C1"]}'
  record '{"reason":"x","affected":"all"}' >/dev/null
  assert_eq 2 "$(check show | jq '[.checks[]|select(.status=="open")]|length')" "all reopens every check"
}

test_the_default_base_and_branch() {
  repo defaults
  put src/app.py two; commit
  refuses "no base and no origin/HEAD" "supply --base" "$TOOL" verdict
  git symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/main
  assert_eq missing "$("$TOOL" verdict | jq -r .verdict)" "origin/HEAD is the default"
  git switch -q --detach
  refuses "a detached HEAD" "detached HEAD" "$TOOL" verdict
}

# /en-fix reads its tests' receipt after verification has written evidence.
test_evidence_keeps_a_receipt() {
  repo receipt
  local receipt="$ROOT/skills/en-fix/scripts/ensemble-verification-receipt"
  git rm -q .gitignore; put src/app.py two; commit
  bash "$receipt" write --check lint=passed --base refs/remotes/origin/main --by test >/dev/null
  record "$TWO" >/dev/null; pass_run
  bash "$receipt" verify --requires lint >/dev/null; assert_exit_code 0 $? "the receipt survives a verification"
  assert_eq "" "$(git status --porcelain)" "and nothing is left to commit"
}

test_holds_and_recipe() {
  repo trees
  local before; before=$(git rev-parse 'HEAD^{tree}')
  put docs/a.md two; commit
  "$TOOL" holds --from "$before" --to HEAD; assert_exit_code 0 $? "docs only"
  put apps/web/page.tsx; put apps/web/.claude/skills/verify/SKILL.md; put .claude/skills/verify/SKILL.md; commit
  refuses "app code between the trees" "apps/web/page.tsx" "$TOOL" holds --from "$before" --to HEAD
  refuses "a tree git cannot find" "" "$TOOL" holds --from 1111111111111111111111111111111111111111 --to HEAD
  assert_eq "apps/web/.claude/skills/verify/SKILL.md
.claude/skills/verify/SKILL.md" "$(check recipe)" "nearest recipe first"
  git rm -rq .claude apps/web/.claude; commit
  assert_eq none "$(check recipe)" "no recipe"
  "$TOOL" >/dev/null 2>&1; assert_exit_code 2 $? "no action is bad usage"
  "$TOOL" settle >/dev/null 2>&1; assert_exit_code 2 $? "settle needs a page"
}

# Each test has its own repository, so they run at once. One that dies leaves no count.
TESTS=$(declare -F | awk '{print $3}' | grep '^test_')
for t in $TESTS; do
  ( TEST_PASS=0; TEST_FAIL=0; cd "$TMP" && "$t"; echo "$TEST_PASS $TEST_FAIL" >"$TMP/$t.count" ) >"$TMP/$t.out" 2>&1 &
done
wait
for t in $TESTS; do
  TEST_NAME="$t"
  cat "$TMP/$t.out"
  if [ -s "$TMP/$t.count" ]; then
    read -r passed failed <"$TMP/$t.count"
    TEST_PASS=$((TEST_PASS + passed)); TEST_FAIL=$((TEST_FAIL + failed))
  else
    fail "$t ended early"
  fi
done
TEST_NAME="ensemble-verify-check"
report
