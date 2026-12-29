#!/usr/bin/env bash
# Exercise the installed reader against real Conductor runs in isolated repos.
set -eu
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
. "$ROOT/tests/lib/assert.sh"
. "$ROOT/tests/en-conductor/qa-fixture.sh"
TEST_NAME="catch-up run evidence"
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
cp -R "$ROOT/skills/en-catch-up" "$scratch/skill"
reader="$scratch/skill/scripts/ensemble-catch-up-run"
trail() { bash "$ROOT/skills/en-conductor/scripts/ensemble-conductor-trail" "$@"; }
check() {
  local result
  result=$(bash "$reader") || { fail "$2" "reader failed"; return; }
  if jq -e "$1" <<<"$result" >/dev/null; then pass "$2"; else fail "$2" "$result"; fi
}
refused() {
  local rc=0
  bash "$reader" "${@:3}" >"$scratch/out" 2>"$scratch/err" || rc=$?
  if [ "$rc" = "$1" ] && [ ! -s "$scratch/out" ] && [ -s "$scratch/err" ]; then
    pass "$2"
  else
    fail "$2" "exit $rc"
  fi
}

git init -q -b main "$scratch/repo"
cd "$scratch/repo"
git config user.email test@example.com
git config user.name Test
echo original >tracked
git add tracked
git commit -qm base
git init -q --bare -b main "$scratch/remote"
git remote add origin "$scratch/remote"
git push -q origin main
check '. == {"state":"absent"}' 'no active run is distinct from failure'
# A trail from before the QA stage was retired still names the stage it is at.
old_qa_trail failed >/dev/null
check '.state=="present" and .next.stage=="qa" and .next.reason=="failed"' 'an older trail stopped in QA is still read'
old_qa_trail passed >/dev/null
check '.next.stage=="learn" and .next.requires==["learn_signal"]' 'an older trail with QA passed goes on to Learn'
rm -rf .git/ensemble/conductor
refused 2 'cannot pass a mutating command' resume
run=$(trail start --route plan --request 'check "quotes"' --done-when 'safe to resume')
trail log decision route options remote_present
git checkout -qb branch
trail log stage plan skipped 'docs/a plan.md'
plan=$(git rev-parse HEAD)
git commit --allow-empty -qm change
check ".head==\"$plan\" and .branch==\"branch\" and .next.stage==\"build\"" 'skipped plan anchors at the ancestor'
trail log stage build ok audited
build=$(git rev-parse HEAD)
if trail log stage build ok twice 2>/dev/null; then fail 'duplicate Build accepted'; fi
trail finish stopped qa interrupted
echo keep >untracked
snapshot() {
  git symbolic-ref HEAD
  git rev-parse HEAD
  git show-ref
  git --git-dir="$scratch/remote" show-ref
  shasum .git/index tracked untracked
  find .git/ensemble -type f -exec shasum {} + | sort
}
snapshot >"$scratch/before"
check '.state=="present" and .request=="check \"quotes\"" and .goal=="safe to resume" and .next.action=="check" and .next.stage=="learn" and .next.requires==["learn_signal"]' 'stopped run reports the original goal and what comes next'
assert_eq "$(trail next --json --resume | jq -cS .)" "$(bash "$reader" | jq -cS .next)" 'replay decision preserved'
snapshot >"$scratch/after"
cmp "$scratch/before" "$scratch/after" && pass 'read leaves state unchanged' || fail 'read wrote state'
echo 'raise RuntimeError("import from checkout")' >json.py
check '.next.action=="check"' 'replay ignores local Python modules'
rm json.py
git config filter.probe.clean 'touch filter-executed && cat'
echo 'tracked filter=probe' >.gitattributes
echo modified >tracked
refused 1 'decline replay before status can run a clean filter'
if [ -e filter-executed ]; then fail 'clean filter ran'; else pass 'filter untouched'; fi
rm .gitattributes
git config --unset filter.probe.clean
git restore tracked
git update-index --add --cacheinfo "160000,$build,child"
refused 1 'submodule configuration cannot be verified'
git update-index --force-remove child
git worktree add -q --detach "$scratch/other"
(cd "$scratch/other" && bash "$reader") | jq -e '.state=="absent"' >/dev/null && pass 'linked worktree isolated' || fail 'leaked another run'
echo pending >>tracked
check '.next.reason=="dirty" and .next.action=="stop"' 'tracked edits stop resume'
git restore tracked
git commit --allow-empty -qm drift
check ".head==\"$build\" and .branch==\"branch\" and .next.reason==\"changed-head\"" 'drift does not replace the Build anchor'
git checkout -q -b other "$build"
check '.next.reason=="changed-head"' 'same commit on a different branch stops'
git checkout -q branch
cp "$run" "$scratch/saved"
: >"$run"
refused 1 'empty trail is unreadable'
assert_eq 'ensemble-catch-up-run: cannot verify run evidence' "$(cat "$scratch/err")" 'empty trail has a bounded diagnostic'
cp "$scratch/saved" "$run"
printf 'ts\tstage\tbuild\tother\t%s\tok\tagain\n' "$plan" >>"$run"
check '.next.reason=="invalid-order" and .next.action=="stop" and .branch=="Unknown" and .head=="Unknown"' 'a rejected row cannot claim a different checkout'
cp "$scratch/saved" "$run"
sed -i.bak '$d' "$run"
printf 'ts\tstage\tqa\tbranch\t%s\tok\tno-proof\n' "$build" >>"$run"
check '.next.reason=="unverified-qa"' 'unverified success cannot bypass QA'
cp "$scratch/saved" "$run"
sed -i.bak '$d' "$run"
printf 'ts\tstage\tqa\tbranch\t%s\tskipped\tneeds_browser false\n' "$build" >>"$run"
git checkout -q --detach "$build"
check '.next.reason=="detached"' 'detached head is a stop'
git checkout -q -B branch "$build"
sed -i.bak 's/	remote_present$/	remote_present --no-ship/' "$run"
check '.next.action=="finish" and .next.reason=="shipping-disabled"' 'no-ship cannot suggest a push'
mv "$run" "$scratch/raw"
ln -s "$scratch/raw" "$run"
refused 1 'symlink refused before calling replay'
rm "$run"
mv "$scratch/raw" "$run"
helper="$scratch/skill/scripts/ensemble-conductor-trail"
mv "$helper" "$scratch/original"
export ORIGINAL="$scratch/original" SWITCH_FROM="$run" SWITCH_TO="$(dirname "$run")/99991231T235959Z-1.tsv"
cat >"$helper" <<'EOF'
set -eu
bash "$ORIGINAL" "$@"
if [ "$1" = next ]; then
  case "$RACE" in
    selection) cp "$SWITCH_FROM" "$SWITCH_TO" ;;
    contents) echo changed >>"$SWITCH_FROM" ;;
    checkout) git checkout -q --detach ;;
  esac
fi
EOF
export RACE=selection
refused 1 'a different selection during replay invalidates the answer'
assert_file_exists "$SWITCH_TO" 'the selection actually changed'
rm "$SWITCH_TO"
cp "$run" "$scratch/intact"
RACE=contents refused 1 'a change to the same run invalidates the answer'
cp "$scratch/intact" "$run"
RACE=checkout refused 1 'a changed checkout invalidates the answer'
rm "$helper"
refused 1 'missing helper is not an absent run'
report
