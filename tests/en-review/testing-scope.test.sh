#!/usr/bin/env bash
set -u
root=$(cd "$(dirname "$0")/../.." && pwd)
. "$root/tests/lib/assert.sh"
TEST_NAME='focused testing'
d=$(mktemp -d)
trap 'rm -rf "$d"' EXIT
mkdir "$d/repo" "$d/scripts"
cd "$d/repo" || exit 1
git init -q -b main
git -c user.name=test -c user.email=test@example.test commit --allow-empty -qm base
script="$d/scripts/ensemble-review-testing"
index="$d/scripts/ensemble-review-index"
cp "$root/skills/en-review/scripts/ensemble-review-testing" "$script" || exit 1
prepare() {
  local rc
  bash "$script" prepare --base main --tests "$d/tests.patch" --patch "$d/patch" >"$d/scope" 2>"$d/err"
  rc=$?
  assert_eq "$1" "$rc" "$2"
  if [ "$1" != 0 ] && [ -s "$d/scope" ]; then fail 'partial pilot output'; fi
}
validate() {
  local rc
  bash "$script" validate --scope "$d/scope" --patch "$d/patch" --response "$d/result" 2>"$d/err"
  rc=$?
  assert_eq "$1" "$rc" "$2"
}
printf 'touch "%s/called"\nexit 1\n' "$d" >"$index"
touch "$d/patch"
export ENSEMBLE_EVAL_FOCUSED_TESTING=0
prepare 2 'disabled'
[ ! -e "$d/called" ] && pass 'disabled never indexes' || fail 'index ran by default'
export ENSEMBLE_EVAL_FOCUSED_TESTING=1
prepare 1 'listing failure stops review'
echo 'exit 2' >"$index"
prepare 2 'unsupported patch uses full input'
cp "$root/skills/en-review/scripts/ensemble-review-index" "$index"
mkdir -p pkg/{test,tests,spec,upper/Tests}
for f in pkg/upper/Tests/a pkg/contest.js pkg/x.spec.js.map prod.js; do echo production >"$f"; done
git add .; git diff main >"$d/patch"
prepare 2 'no test blocks'
for f in pkg/test/a pkg/tests/b pkg/spec/c x.test.js x.spec.py; do echo check >"$f"; done
git add .; git diff main >"$d/patch"
prepare 0 'mixed branch'
python3 - "$d/scope" "$d/patch" "$d/tests.patch" <<'PY' && pass 'all paths, only complete test blocks' || fail 'incorrect tests or index'
import json,sys
scope = json.load(open(sys.argv[1]))
patch = open(sys.argv[2],"rb").read()
assert len(scope["files"]) == 9
paths = ['pkg/spec/c','pkg/test/a','pkg/tests/b','x.spec.py','x.test.js']
blocks = [patch[f["start"]:f["end"]] for f in scope["files"] if f["path"] in paths]
assert len(blocks) == len(paths) and b''.join(blocks) == open(sys.argv[3],"rb").read()
PY
jq '{status:"complete", reviewed_paths:[.files[].path], unread_paths:[], findings:[]}' "$d/scope" >"$d/good"
cp "$d/good" "$d/result"
validate 0 'every indexed path read'
jq 'del(.status)' "$d/good" >"$d/result"
validate 0 'omitted status retains the shared schema default'
for change in '.findings="see synthesis"' 'del(.findings)' '.findings=["see synthesis"]' \
  'del(.reviewed_paths[0])' 'del(.unread_paths)' '.reviewed_paths+=["extra"]' \
  '.reviewed_paths+=[.reviewed_paths[0]]' '.unread_paths=[.reviewed_paths[0]]' \
  '.reviewed_paths-=["prod.js"]|.unread_paths=["prod.js"]' '.status="incomplete"' '.unreadable=["plan.md"]'; do
  jq "$change" "$d/good" >"$d/result"
  validate 1 "incomplete: $change"
done
cp "$d/good" "$d/result"
echo changed >>"$d/patch"
validate 1 'patch changed during review'
printf 'cat "%s/scope.saved"\n' "$d" >"$index"
cp "$d/scope" "$d/scope.saved"
rm "$d/tests.patch"
prepare 2 'stale digest before dispatch'
assert_contains "$(cat "$d/err")" 'patch changed' 'digest mismatch triggers fallback'
rm "$d/patch"
prepare 2 'host lost access after indexing'
report
