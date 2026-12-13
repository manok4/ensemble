#!/usr/bin/env bash
set -u
root=$(cd "$(dirname "$0")/../.." && pwd)
. "$root/tests/lib/assert.sh"
TEST_NAME="repeated patch estimate"
d=$(mktemp -d)
trap 'rm -rf "$d"' EXIT
mkdir "$d/repo"; cd "$d/repo" || exit 1
git init -q -b main
git config core.fileMode true
for dir in skills/{a,b,c,distinct,mode} outside; do
  mkdir -p "$dir"
  printf 'base\n' >"$dir/common"
done
echo different >skills/distinct/common
echo old >skills/a/delete
ln -s common skills/a/link
git add .
git -c user.name=test -c user.email=test@example.test commit -qm base
capture() {
  git diff main >"$d/patch"
  bash "$root/skills/en-review/scripts/ensemble-review-index" --base main --patch "$d/patch" >"$d/index" || exit 1
}
compare() { "$root/tests/evals/repeated-patch" --index "$d/index" --patch "$d/patch" >"$d/report" 2>"$d/err"; }
unchanged() {
  compare && jq -e '.groups==[] and .candidate_bytes==.original_bytes' "$d/report" >/dev/null &&
    pass "$1" || fail "$1"
}
for f in skills/{a,b,c}/common; do echo tiny >>"$f"; done
capture
unchanged 'mapping cost defeats a short hunk'
printf '%01024d\n' 1 >>skills/a/common
for f in skills/{b,c,mode,distinct}/common outside/common; do cp skills/a/common "$f"; done
chmod +x skills/mode/common
git add skills/a/common
git rm -q skills/a/delete
ln -sf nowhere skills/a/link
cp skills/a/common skills/a/added
git add skills/a/added
capture
compare && jq -e '.groups|length==1 and .[0].representative=="skills/a/common" and
  .[0].paths==["skills/a/common","skills/b/common","skills/c/common"]' "$d/report" >/dev/null &&
  pass 'group staged and unstaged copies only' || fail 'wrong grouping'
assert_eq "$(wc -c <"$d/patch" | tr -d ' ')" "$(jq -r .original_bytes "$d/report")" 'byte size includes every file'
jq -e '.candidate_bytes<.original_bytes and .candidate_bytes>.original_bytes-2048' "$d/report" >/dev/null &&
  pass 'mapping bytes count' || fail 'missing cost or reduction'
# Keep metadata and the first hunk line identical. Vary one byte in the body.
python3 - "$d/index" "$d/patch" <<'PY'
import json, hashlib, sys
from pathlib import Path
manifest, source = map(Path, sys.argv[1:])
data = json.loads(manifest.read_bytes())
row = next(r for r in data["files"] if r["path"] == "skills/c/common")
patch = bytearray(source.read_bytes())
patch[row["end"]-2] = ord("2")
data["patch_sha256"] = hashlib.sha256(patch).hexdigest()
source.write_bytes(patch)
manifest.write_text(json.dumps(data))
PY
compare && jq -e '.groups[0].paths==["skills/a/common","skills/b/common"]' "$d/report" >/dev/null &&
  pass 'compare the whole hunk body' || fail 'different hunk grouped'
capture
echo drift >>skills/c/common
if compare; then fail 'accepted stale content'; else pass 'stale post-image rejected'; fi
echo drift2 >>skills/b/common
capture
unchanged 'different content, mode, original blob or non-skill path cannot group'
mv skills/b/common moved
if compare; then fail 'accepted missing live file'; else pass 'missing live file rejected'; fi
mv moved skills/b/common
echo extra >>"$d/patch"
if compare; then fail 'accepted stale index'; else pass 'stale patch rejected'; fi
capture
jq '.files[0].start=1' "$d/index" >"$d/bad"
mv "$d/bad" "$d/index"
if compare; then fail 'accepted a missing byte'; else pass 'invalid slices rejected'; fi
report
