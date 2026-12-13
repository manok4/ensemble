#!/usr/bin/env bash
# Use the same tracked and untracked patch producers as persona-dispatch.md.
set -u
root=$(cd "$(dirname "$0")/../.." && pwd)
. "$root/tests/lib/assert.sh"
TEST_NAME="review index"
index="$root/skills/en-review/scripts/ensemble-review-index"
d=$(mktemp -d)
trap 'rm -rf "$d"' EXIT
mkdir "$d/repo"; cd "$d/repo" || exit 1
git init -q -b main
mkdir src
for f in edit removed rename 'src/with space'; do echo "$f" >"$f"; done
git add .
git -c user.name=test -c user.email=test@example.test commit -qm base
git switch -qc topic
git mv rename renamed
echo staged >>edit
git add edit
git -c user.name=test -c user.email=test@example.test commit -qm topic
echo staged >>edit
git add edit
echo unstaged >>'src/with space'
git rm -q removed
mkdir tests
echo new >tests/one
echo review >plan.md
echo omitted >plan.md.bak
patch="$d/patch"
git diff main -- . ':(exclude)plan.md' >"$patch"
for f in plan.md.bak tests/one; do git diff --no-index /dev/null "$f" >>"$patch"; done
run() {
  local want=$1 label=$2 rc
  "$index" --base main --patch "$patch" --plan plan.md >"$d/index" 2>"$d/err"
  rc=$?
  assert_eq "$want" "$rc" "$label"
  if [ "$want" != 0 ] && [ -s "$d/index" ]; then fail 'partial index leaked'; fi
}
(cd src && "$index" --base main --patch "$patch" --plan plan.md >"$d/index") &&
python3 - "$d/index" "$patch" <<'PY' && pass 'root scope and exact slices' || fail 'bad patch index'
import hashlib, json, sys
data = json.load(open(sys.argv[1]))
patch = open(sys.argv[2], 'rb').read()
assert hashlib.sha256(patch).hexdigest() == data["patch_sha256"]
files = data["files"]
assert [row["path"] for row in files] == ["edit","removed","renamed","src/with space","plan.md.bak","tests/one"]
assert [row["old_path"] for row in files] == [None,None,"rename",None,None,None]
assert b''.join(patch[f['start']:f['end']] for f in files) == patch
for f in files:
    assert patch[f["start"]:f["end"]].startswith(b'diff --git a/')
PY
mkdir "$d/bin"
cat >"$d/bin/git" <<'SH'
#!/bin/bash
[ "$1" != "$BROKEN" ] || exit 42
exec "$REAL_GIT" "$@"
SH
chmod +x "$d/bin/git"
export REAL_GIT=$(command -v git)
for cmd in diff ls-files; do
  PATH="$d/bin:$PATH" BROKEN="$cmd" run 1 "failed $cmd with no stdout is fatal"
done
cp edit "$d/edit"
echo changed >>edit
run 2 'stale patch with the same paths'
cp "$d/edit" edit
run 0 'restored exact patch before unknown block'
echo 'diff --cc unknown' >>"$patch"
run 2 'unrecognized block'
git init -q -b main "$d/empty"
cd "$d/empty" || exit 1
git -c user.name=test -c user.email=test@example.test commit -qm empty --allow-empty
: >"$patch"
run 0 'successful empty listings'
assert_eq '[]' "$(jq -c .files "$d/index")" 'empty scope'
PATH="$d/bin:$PATH" BROKEN=ls-files run 1 'failed empty listing is not a clean patch'
printf '\0binary' >bin
git diff --no-index /dev/null bin >"$patch"
run 2 'binary patch'
mv bin $'quoted\tname'
echo text >$'quoted\tname'
git diff --no-index /dev/null $'quoted\tname' >"$patch"
run 2 'quoted path'
patch="$d/absent"
run 1 'missing patch'
report
