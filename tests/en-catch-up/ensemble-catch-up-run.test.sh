#!/usr/bin/env bash
# Exercise the installed reader against real Conductor runs in isolated repos.
set -eu
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
. "$ROOT/tests/lib/assert.sh"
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
refused 2 'cannot pass a mutating command' resume
run=$(trail start --route plan --request 'check "quotes"' --done-when 'safe to resume')
trail log decision route options 'remote_present --no-ship'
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
check '.state=="present" and .request=="check \"quotes\"" and .goal=="safe to resume" and .next.action=="check" and .next.requires==["browser_qa"]' 'stopped run reports the original goal and required QA'
assert_eq "$(trail next --json --resume | jq -cS .)" "$(bash "$reader" | jq -cS .next)" 'replay decision preserved'
snapshot >"$scratch/after"
cmp "$scratch/before" "$scratch/after" && pass 'read leaves state unchanged' || fail 'read wrote state'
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
printf 'ts\tstage\tbuild\tbranch\t%s\tok\tagain\n' "$build" >>"$run"
check '.next.reason=="invalid-order" and .next.action=="stop"' 'already damaged trail stays stopped'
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
check '.next.action=="finish" and .next.reason=="shipping-disabled"' 'no-ship cannot suggest a push'
mv "$run" "$scratch/raw"
ln -s "$scratch/raw" "$run"
refused 1 'symlink refused before calling replay'
rm "$run"
mv "$scratch/raw" "$run"
cp "$scratch/skill/scripts/ensemble-conductor-trail" "$scratch/original"
# Replace the selected run between latest and next in this isolated installation.
sed -i.bak '/^  next) /i\
  next) cp "$SWITCH_FROM" "$SWITCH_TO"; cmd_next "$@" ;;
' "$scratch/skill/scripts/ensemble-conductor-trail"
export SWITCH_FROM="$run" SWITCH_TO="$(dirname "$run")/99991231T235959Z-1.tsv"
refused 1 'a different selection during replay invalidates the answer'
assert_file_exists "$SWITCH_TO" 'the selection actually changed'
mv "$scratch/original" "$scratch/skill/scripts/ensemble-conductor-trail"
mv "$scratch/skill/scripts/ensemble-conductor-trail" "$scratch/helper"
refused 1 'missing helper is not an absent run'
report
